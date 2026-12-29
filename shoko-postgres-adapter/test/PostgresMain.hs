module Main (main) where

import PostgresTests (postgresTests)
import Test.Tasty (defaultMain)

main :: IO ()
main = defaultMain postgresTests
