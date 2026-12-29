module PostgresTests (postgresTests) where

import Control.Exception (bracket)
import Control.Monad (unless)
import Data.String (fromString)
import Data.Text qualified as Text
import Hasql.Connection qualified as C
import Hasql.Connection.Settings qualified as CS
import Hasql.Session qualified as S
import Hedgehog (evalIO, property, withTests)
import Shoko
import Shoko.Adapter.Postgres qualified as Pg
import Shoko.Clock
import System.Environment (getEnv)
import Test.Tasty
import Test.Tasty.Hedgehog (testPropertyNamed)

check :: Bool -> IO ()
check value = unless value (fail "adapter assertion failed")

test :: String -> IO () -> TestTree
test title action = testPropertyNamed title (fromString title) (withTests 1 (property (evalIO action)))

ident :: Text.Text -> Pg.Identifier
ident name = either (error . Text.unpack) id (Pg.identifier name)

table :: Pg.Table
table = Pg.Table (ident "fixture") (ident "accounts")

scope :: Pg.Scope
scope = Pg.Scope (BusinessKeyName "accountId") (ident "id")

context :: Text.Text -> Int -> IO CallContext
context key budget = do
  let Clock now _ _ _ = realClock
  start <- now
  let end = MonotonicTime (monotonicMicros start + toInteger budget)
  pure (detachedCallContext realClock end end Nothing (Just (ByBusinessKey (BusinessKeyName "accountId") key)))

query :: Text.Text -> Pg.Query a -> IO (Either Pg.PostgresFailure (a, Pg.Sample))
query key descriptor = do
  resource <- Pg.postgres . Text.pack <$> getEnv "SHOKO_TEST_PG"
  call <- context key 2000000
  Pg.runQuery call resource descriptor

valueIs :: (Eq a) => a -> Either e (a, b) -> Bool
valueIs expected (Right (actual, _)) = expected == actual
valueIs _ _ = False

postgresTests :: TestTree
postgresTests =
  testGroup
    "real PostgreSQL"
    [ test "existence count and scoped absence" $ do
        query "one" (Pg.rowExists table scope Nothing) >>= check . valueIs True
        query "one" (Pg.rowCount table scope Nothing) >>= check . valueIs 1
        query "not-one" (Pg.rowAbsent table scope Nothing) >>= check . valueIs True
        query "one' OR true --" (Pg.rowCount table scope Nothing) >>= check . valueIs 0,
      test "typed conjunction and null absent multiple values" $ do
        let condition = Pg.andAlso (Pg.equals (ident "amount") Pg.SqlInt64 1) (Pg.equals (ident "active") Pg.SqlBool True)
        query "one" (Pg.rowCount table scope (Just condition)) >>= check . valueIs 1
        let column = Pg.columnValue table scope Nothing (ident "value") Pg.SqlText
        query "missing" column >>= check . valueIs Pg.NoRows
        query "null" column >>= check . valueIs Pg.NullValue
        query "one" column >>= check . valueIs (Pg.OneValue "value")
        query "many" column >>= check . valueIs Pg.MultipleRows,
      test "identifier and correlation rejection" $ do
        check (either (const True) (const False) (Pg.identifier "accounts; DROP TABLE accounts"))
        let noCorrelation = detachedCallContext realClock (MonotonicTime 999999) (MonotonicTime 999999) Nothing Nothing
        answer <- Pg.runQuery noCorrelation (Pg.postgres "not-a-connection") (Pg.rowExists table scope Nothing)
        check (either (== Pg.CorrelationUnavailable) (const False) answer),
      test "decoding failure is unavailable, never empty" $ do
        answer <- query "one" (Pg.columnValue table scope Nothing (ident "value") Pg.SqlInt64)
        unless (either (== Pg.DecodeUnavailable) (const False) answer) (fail (show answer)),
      test "server-side timeout respects the remaining request budget" $ do
        settings <- Text.pack <$> getEnv "SHOKO_TEST_PG"
        call <- context "slow" 40000
        answer <- Pg.runQuery call (Pg.postgres settings) (Pg.rowExists (Pg.Table (ident "fixture") (ident "slow")) scope Nothing)
        check (either (== Pg.DeadlineExpired) (const False) answer),
      test "read credential cannot mutate and permission error is typed" $ do
        settings <- Text.pack <$> getEnv "SHOKO_TEST_PG"
        bracket (C.acquire (CS.connectionString settings)) (either (const (pure ())) C.release) $ \case
          Left _ -> fail "fixture connection failed"
          Right connection -> C.use connection (S.script "INSERT INTO fixture.accounts(id) VALUES ('forbidden')") >>= check . either (const True) (const False)
        answer <- query "one" (Pg.rowCount (Pg.Table (ident "pg_catalog") (ident "pg_authid")) (Pg.Scope (BusinessKeyName "accountId") (ident "rolname")) Nothing)
        check (either (== Pg.PermissionDenied) (const False) answer)
    ]
