-- | The bounded read-only PostgreSQL scanner shared by the SQL event stores.
-- It is exposed for the store adapter packages and has no stability promise.
module Shoko.Adapter.EventStore.Sql
  ( Fetch,
    newSqlReader,
    sqlHandlerSupport,
  )
where

import Control.Exception (bracket)
import Data.Int (Int32, Int64)
import Data.Set qualified as Set
import Data.Text qualified as Text
import Data.Unique (hashUnique, newUnique)
import Hasql.Connection qualified as Connection
import Hasql.Connection.Settings qualified as Settings
import Hasql.Decoders qualified as D
import Hasql.Encoders qualified as E
import Hasql.Session qualified as Session
import Hasql.Statement (unpreparable)
import PostgresqlConnectionString qualified as ConnectionString
import Shoko.Adapter.EventStore.Internal
import Shoko.Adapter.Postgres.Query (identifier)
import Shoko.Binding
import Shoko.Clock
import Shoko.Identifier
import Shoko.Observation (PublicValue (..))
import Shoko.Prelude

type Fetch = EventScope -> Int64 -> Int32 -> Session.Session [StoreEvent]

-- | SQL stores read streams and categories with payload-field or execution
-- correlation; topics and record correlation are never reinterpreted.
sqlQuerySupport :: EventQuery a -> Either Text ()
sqlQuerySupport (EventQuery _ scope _ mode _ _) = case (scope, mode) of
  (TopicScope _, _) -> Left "unsupported-event-scope"
  (_, BusinessKeyRecordKey _) -> Left "unsupported-correlation-source"
  (_, BusinessKeyHeader _ _) -> Left "unsupported-correlation-source"
  _ -> Right ()

sqlHandlerSupport :: EventQuery a -> Either HandlerBuildError ()
sqlHandlerSupport (EventQuery _ scope _ mode _ _) = case (scope, mode) of
  (TopicScope _, _) -> Left (UnsupportedEventScope (scopeKind scope))
  (_, BusinessKeyRecordKey _) -> Left (UnsupportedCorrelationSource (correlationSourceKind mode))
  (_, BusinessKeyHeader _ _) -> Left (UnsupportedCorrelationSource (correlationSourceKind mode))
  _ -> Right ()

newSqlReader :: Text -> Text -> SourceId -> EventQuery a -> Fetch -> IO (Either Text (Reader a))
newSqlReader settings schema source query fetch = case (sqlQuerySupport query, identifier schema) of
  (Left err, _) -> pure (Left err)
  (_, Left _) -> pure (Left "invalid-event-schema")
  _ | Left _ <- ConnectionString.parse settings -> pure (Left "invalid-event-connection-settings")
  _
    | Text.null (Text.strip settings) -> pure (Left "invalid-event-reader")
    | otherwise -> newReader source query (sqlScanner settings schema query fetch)

-- | Re-scan the entire bounded scope in one repeatable-read snapshot. A global
-- high-water mark cannot skip a delayed lower-position commit in another stream.
sqlScanner :: Text -> Text -> EventQuery a -> Fetch -> Scanner
sqlScanner settings schema (EventQuery (Limits pageSize pages _) scope _ _ _ _) fetch = Scanner baselineIds finite
  where
    baselineIds clock deadline =
      snapshot clock deadline >>= \case
        Left err -> pure (Left err)
        Right (_, False) -> pure (Left "event-baseline-scan-limit")
        Right (rows, True) -> do
          token <- Text.pack . show . hashUnique <$> newUnique
          pure (Right (Set.fromList [key | StoreEvent {identity = key} <- rows], token))
    finite clock deadline =
      fmap
        ( \(rows, complete) ->
            let scannedPositions = [pos | StoreEvent {position = pos} <- rows]
                scanBounds = case scannedPositions of
                  [] -> []
                  first : _ -> [("scan-from-position", PublicCount (toInteger first)), ("scan-through-position", PublicCount (toInteger (last scannedPositions)))]
             in Scan rows complete True scanBounds
        )
        <$> snapshot clock deadline
    snapshot (Clock now _ _ bound) deadline = do
      answer <- bound deadline $
        bracket (Connection.acquire (Settings.connectionString settings)) (either (const (pure ())) Connection.release) $ \case
          Left _ -> pure (Left "event-source-unavailable")
          Right connection -> do
            current <- now
            result <- Connection.use connection $ do
              Session.script "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY"
              _ <- Session.statement (Text.pack (show (max 1 ((differenceMicros deadline current) `div` 1000)))) (setting "statement_timeout")
              _ <- Session.statement ("\"" <> schema <> "\", pg_catalog") (setting "search_path")
              rows <- pageThrough pages (-1) []
              Session.script "COMMIT"
              pure rows
            pure (either (const (Left "event-source-unavailable")) id result)
      pure (maybe (Left "event-source-deadline") id answer)
    setting key = unpreparable ("SELECT set_config('" <> key <> "', $1, true)") (E.param (E.nonNullable E.text)) (D.singleRow (D.column (D.nonNullable D.text)))
    pageThrough remaining cursor acc = do
      rows <- fetch scope cursor pageSize
      let positions = [pos | StoreEvent {position = pos} <- rows]
          progress = and (zipWith (<) (cursor : positions) positions)
      if not progress
        then pure (Left "event-cursor-did-not-advance")
        else case reverse positions of
          [] -> pure (Right (concat (reverse acc), True))
          latest : _
            | length rows < fromIntegral pageSize -> pure (Right (concat (reverse (rows : acc)), True))
            | remaining <= 1 || latest == maxBound -> pure (Right (concat (reverse (rows : acc)), False))
            | otherwise -> pageThrough (remaining - 1) latest (rows : acc)
