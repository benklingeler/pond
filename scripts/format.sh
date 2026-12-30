#!/bin/sh
# Formats all Swift files. The rules are in .swift-format.
set -eu
cd "$(dirname "$0")/.."

swift format --in-place --recursive Sources Tests demo Package.swift
