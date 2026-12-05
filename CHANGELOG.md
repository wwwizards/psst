# psst - Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [0.6.3] - 2026-12-04

Issue: [#14](https://github.com/wwwizards/psst/issues/14)

### Fixed
- Cold start: `psst.psd1` required Pester 5.7.0, so on a host with only the built-in Pester 3.4.0, `Import-Module psst` failed before psst's own Pester auto-install could run. `RequiredModules` is removed: a direct `Import-Module psst` now installs Pester >= 5.7.0 if missing (from PSGallery, via `tools/Install-PsstPrereqs.ps1`), unloads any older loaded Pester and imports Pester >= 5.7.0. Set `PSST_NO_AUTOINSTALL=1` to get a clear error with the fix-up command instead of an install.
- New `tools/Install-PsstPrereqs.ps1` is the only place Pester gets installed (`-CheckOnly` reports without installing, exit 2). `Install-psst.ps1` (unless `-SkipPrereqs`), `tools/Test-Psst.ps1` and module import run it; the installer copies it into the installed module.

### Added
- `.HANDOFF/` (README, PROTOCOL, STATE, FEATURE, DESIGN, SESSIONS) so a new agent or contributor can resume from a clean checkout. FEATURE carries the triage of the 261204 code review (CR-001..CR-012).
- AGENTS.md cold-start section; `.temp/` ignored.
- README infographic and handoff triage of the subsequent static v0.6.3 review (CR-013..CR-017); no runtime changes in this follow-up.

## [0.6.2] - 2026-12-04

Issue: [#11](https://github.com/wwwizards/psst/issues/11)

### Added
- `PSST_COMPAT=0.5` environment switch. Hosts whose scripts parse psst output (Phoenix) keep the v0.5.0 contract after upgrading, with no code changes on their side:
  - summary layout and `dd/MM/yyyy` time (no `Root:`, `Not run:`, `Failed blocks:` or NO TESTS RAN);
  - exit `1` only for failed tests; `Total` = Pester `TotalCount`;
  - original selection wording; folder arguments stay name patterns;
  - network context always on; telemetry `Phoenix-CPAs` / `VDI-Manager` / `smoke` plus `[TELEMETRY DEBUG]` lines (`PSST_TENANT`/`PSST_PROJECT` still override);
  - "Failed tests:" list built with v0.5.0's own lookup and `[file] | Describe | Context | Name` format, and the heading is printed whenever FailedCount > 0.
- Parity test: runs the released `v0.5.0` tag and compat mode on the same failing fixture (offline, using stubs) and checks the summary blocks match line by line.
- Tag `v0.5.0` on `main` as the rollback point.

## [0.6.1] - 2026-12-04

Issue: [#10](https://github.com/wwwizards/psst/issues/10)

### Fixed
- A folder passed as an argument was treated as a name pattern, so `psst D:\repo smoke` searched the current directory. Path-like arguments that are existing folders now become `-RootPath` (an explicit `-RootPath` wins).
- A run where no test executed (e.g. no test carries the requested tag) reported `0%` and exited `0`. It now prints **NO TESTS RAN**, records `FAIL · no tests ran`, and exits `1`.
- `Total Tests` counted tests filtered out by tag; it now counts executed tests, and a `Not run:` line shows the filtered ones.

### Changed
- Selection messages say "file(s) queued" instead of "test(s) running"; `Selected tests:` is now `Selected files:`.
- The summary shows the resolved `Root:` folder, and `now:` uses ISO 8601 like TESTING.md.

## [0.6.0] - 2026-12-04

### Added
- **`-Record` / `-RecordPath` / `-Note`**: prepend the run summary to `TESTING.md`, newest first, under a `<!-- psst:runs -->` marker; creates the file if missing, writes UTF-8 without BOM ([#1](https://github.com/wwwizards/psst/issues/1))
- **`-NetworkContext`** switch and `PSST_NETCTX`, `PSST_TENANT`, `PSST_PROJECT` env vars ([#3](https://github.com/wwwizards/psst/issues/3))
- Self-tests `tests/psst.unit.Tests.ps1` and `tests/psst.integration.Tests.ps1`, `tools/Test-Psst.ps1`, `TESTING.md`, `AGENTS.md` ([#2](https://github.com/wwwizards/psst/issues/2))
- `Install-psst.ps1 -DestinationRoot` and `-NoImport`

### Changed
- Network context (public IP lookup) is **opt-in**; by default psst makes no outbound calls ([#3](https://github.com/wwwizards/psst/issues/3))
- Telemetry labels come from env vars (defaults `local` / RootPath leaf) instead of hard-coded values; debug lines moved to `-Verbose` ([#3](https://github.com/wwwizards/psst/issues/3))
- The summary `Command:` is rebuilt from bound parameters, so splatted or `exit (psst ...)` calls record the psst command itself
- Summary, record, telemetry and exit-code handling are shared by ON and OFF modes
- `Install-psst.ps1` reads the version from `psst.psd1`, installs side by side per version, resolves the redirected Documents folder, and re-imports after install ([#5](https://github.com/wwwizards/psst/issues/5))

### Fixed
- Exit code is also set in `$LASTEXITCODE`; failing blocks (e.g. `BeforeAll`) and test files that fail to run now fail the run ([#8](https://github.com/wwwizards/psst/issues/8))
- The mode toggle honors the documented `PSST_MODE` (the legacy `PSST` still works) ([#4](https://github.com/wwwizards/psst/issues/4))
- Installer no longer installs into a hard-coded `0.4.0` folder ([#5](https://github.com/wwwizards/psst/issues/5))
- `ProjectUri`, README install path ([#4](https://github.com/wwwizards/psst/issues/4))

---

## [0.5.0] - 2025-11-14

### Added
- **Category-based test execution** via Pester tags (`smoke`, `integration`, `unit`, `sanity`, `cost`, `phase07`, `phase08`)
- **Tag→Category mapping**: Automatically filters tests by Pester tags when category patterns are used
- **Fallback behavior**: If no files match by name, falls back to tag-only filtering across all test files
- **Mode toggle**: `$env:PSST_MODE='ON|OFF'` for debugging/troubleshooting
  - `OFF` mode bypasses all psst intelligence and uses pure Pester passthrough
  - Visual indicators show current mode at startup
- **Enhanced help documentation**: Updated `Get-Help psst` with category examples and mapping table
- **Network context telemetry**: Captures public IP, VPN detection, NAT status (when `Get-NetworkContext` available)
- **Telemetry footer**: Displays operator IP, VPN/NAT flags in test summary

### Changed
- **Pester dependency**: Now requires Pester >= 5.7.0 (auto-installs if missing)
- **Enhanced summary output**: Shows category tags, success rate percentage, detailed telemetry
- **README**: Comprehensive documentation for category tags, mode toggle, and troubleshooting

### Fixed
- Tag filtering now works correctly with filename fallback logic
- Mode toggle prevents psst logic from interfering when debugging test issues

---

## [0.4.0] - 2025-11-04

### Changed
- **Rebranded** from PesterTester to `psst` (PowerShell Script Tester)
- Removed `pt` alias for cleaner module namespace
- Auto-install Pester if not present (>= 5.5.0 at time)
- Global installation ready (instructions in README)

### Added
- Module manifest (`.psd1`) for proper PowerShell Gallery support
- `Install-psst.ps1` helper script for frictionless setup

---

## [1.1.0] - 2025-11-03 (as PesterTester)

### Added
- Fuzzy pattern matching for test discovery
- Multi-pattern support (run multiple test groups with one command)
- Archive folder exclusion (automatic `*\archive\*` filtering)
- Colored summary output with success metrics
- Exit code support for CI/CD pipelines

---

## [1.0.1] - 2025-11-02 (as PesterTester)

### Fixed
- Path resolution issues on recursive searches
- Improved error messages for missing test files

---

## [1.0.0] - 2025-11-01 (as PesterTester)

### Added
- Initial release as PesterTester
- Basic test discovery and execution
- Pattern matching for folder/file names
