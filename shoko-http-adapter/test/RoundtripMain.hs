module Main (main) where

import HttpTests (roundtripTests)
import Test.Tasty (defaultMain)

main :: IO ()
main = defaultMain roundtripTests
