#!/usr/bin/env nu

# These registry releases predate the removal of JSON manifests from MoonBit.
const LEGACY_RELEASES = [
  'bikallem/blit@0.2.2'
  'bikallem/compress@0.3.4'
  'ivgtr/moonzip@0.2.4'
  'moonbitlang/async@0.16.7'
  'moonbitlang/x@0.4.40'
]

def command-output [name: string]: record -> string {
  let result = $in
  if $result.exit_code != 0 {
    let details = [$result.stderr $result.stdout] | str join (char nl) | str trim
    error make {msg: $'($name) failed with exit code ($result.exit_code)', help: $details}
  }
  $result.stdout
}

# `moon fetch` extracts legacy archives before reporting the unsupported manifest.
def migrate-dependency [work_dir: path, dep: record]: nothing -> path {
  let release = $'($dep.name)@($dep.version)'
  let source = $work_dir | path join '.repos' $dep.name $dep.version
  let manifest = $source | path join 'moon.mod.json'
  let fetched = (^moon -C $work_dir fetch --no-update $release | complete)
  let unsupported_manifest = ($manifest | path exists) and (
    $fetched.stderr | str contains '`moon.mod.json`'
  ) and (
    ($fetched.stderr | str contains 'is no longer supported') or
    ($fetched.stderr | str contains 'legacy `moon.mod.json` format')
  )
  if not $unsupported_manifest {
    $fetched | command-output $'moon fetch ($release)' | ignore
  }

  # The old exclude field controlled packaging and is rejected even by moon fmt.
  if ($manifest | path exists) {
    open $manifest | reject --optional exclude | to json | save --force $manifest
  }

  if $release == 'bikallem/compress@0.3.4' {
    [
      '///|'
      'pub extend Adler32 with Hasher::{size, reset, update, checksum}'
      ''
      '///|'
      'pub extend CRC32 with Hasher::{size, reset, update, checksum}'
      ''
      '///|'
      'pub extend XXH32 with Hasher::{size, reset, update, checksum}'
      ''
    ] | str join (char nl) | save ($source | path join 'checksum' 'bench_compat.mbt')
    "///|\npub extend CompressError with Show::{to_string}\n"
      | save ($source | path join 'flate' 'bench_compat.mbt')
  }

  ^moon -C $source fmt | complete | command-output $'moon fmt ($release)' | ignore
  $source
}

def prepare-workspace [work_dir: path]: nothing -> path {
  let graph = (^moon tree --json | complete | command-output 'moon tree' | from json)
  let legacy = $graph.modules | where {|dep| $'($dep.name)@($dep.version)' in $LEGACY_RELEASES }
  let dependencies = $legacy | each {|dep| migrate-dependency $work_dir $dep }

  let workspace = $work_dir | path join 'moon.work'
  let members = [$env.PWD ...$dependencies] | to json
  $'members = ($members)' | save $workspace
  $workspace
}

def main [mode: string = 'report', output: string = ''] {
  let target = 'native'
  let work_dir = mktemp --directory
  let destination = 'src/benchmarks'
  let bench_json = $work_dir | path join 'bench.json'
  let sizes_json = $work_dir | path join 'sizes.json'
  let report = $work_dir | path join 'bench.md'

  try {
    let workspace = with-env {MOON_WORK: 'off'} { prepare-workspace $work_dir }
    with-env {MOON_WORK: $workspace} {
      if $mode == 'bench' {
        ^moon bench $destination --diagnostic-limit 10
        if $env.LAST_EXIT_CODE != 0 { error make {msg: 'moon bench failed'} }
      } else {
        let bench_args = if $mode == 'json' { [] } else { [--target $target] }
        let timings = (
          ^moon bench $destination ...$bench_args --diagnostic-limit 10
          | complete
          | command-output 'moon bench'
        )
        if $mode == 'json' {
          let args = if ($output | is-not-empty) { [--save $output] } else { [] }
          $timings | ^$nu.current-exe --stdin bench/parse-bench.nu ...$args
          if $env.LAST_EXIT_CODE != 0 { error make {msg: 'benchmark parsing failed'} }
        } else {
          $timings | ^$nu.current-exe --stdin bench/parse-bench.nu --target $target | save $bench_json

          let size_test = $destination | path join 'size_test.mbt'
          let sizes = (
            ^moon test $size_test --target $target -v --diagnostic-limit 10
            | complete
            | command-output 'moon test'
          )
          $sizes | ^$nu.current-exe --stdin bench/parse-sizes.nu | save $sizes_json
        }
      }
    }

    if $mode == 'report' {
      ^$nu.current-exe src/benchmarks/gen-report.nu $work_dir o> $report
      ^oxfmt $report $bench_json $sizes_json
      mv --force $bench_json $sizes_json $report $destination
      print $'Saved benchmark report to ($destination)/bench.md'
    }
  } finally {
    rm --recursive --force $work_dir
  }
}
