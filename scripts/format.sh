#!/bin/sh
# Rewrites the Swift sources and tests in place with the checked-in .swift-format.
set -eu

cd "$(dirname "$0")/.."

swift format format --in-place --recursive --parallel Package.swift Sources Tests
