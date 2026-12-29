module Main (main) where

import HttpTests (httpTests)
import Test.Tasty (defaultMain)

main :: IO ()
main = defaultMain httpTests
