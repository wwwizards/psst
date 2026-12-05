# psst - PowerShell Script Tester

**Make testing simple**: `psst network`, `psst 01`, `psst smoke` 🧪

## Overview
**psst** (PowerShell Script Tester) is a smart Pester test runner with fuzzy pattern matching and network context telemetry. No more typing full paths - just use keywords!
![PSST v0.6.x infographic showing its workflow, common commands, argument reference, and pre-commit sequence](INFOGRAPHIC.png)
**v0.6.3:**
- 🧊 **Cold start**: `Import-Module psst` works on a fresh host (Windows ships Pester 3.4.0); missing Pester >= 5.7.0 is installed by `tools/Install-PsstPrereqs.ps1` (`PSST_NO_AUTOINSTALL=1` opts out)

**v0.6.2:**
- 🧷 **`PSST_COMPAT=0.5`**: one environment variable keeps the v0.5.0 output contract on hosts whose scripts parse it

**v0.6.1 fixes:**
- 📁 **Folder argument = root**: `psst D:\repo smoke sanity` tests that repo
- 🛑 **NO TESTS RAN fails**: a run where nothing executed exits `1` instead of passing at 0%

**v0.6.0 enhancements:**
- 📝 **`-Record`**: prepends each run's summary to `TESTING.md`, newest first (pre-commit gate)
- 🚦 **Exit code**: sets `$LASTEXITCODE`; failing blocks/test files now fail the run
- 🔒 **Opt-in network context**: no outbound calls unless `-NetworkContext` / `PSST_NETCTX=ON`
- 📦 **Side-by-side install**: `Install-psst.ps1` installs per version and re-imports on update

**v0.5.0 enhancements:**
- 🌐 **Network context telemetry**: captures public IP, VPN detection, NAT status
- 📊 **Enhanced summary**: displays operator IP, VPN/NAT in footer
- 🔒 **Formal Pester dependency**: requires Pester >= 5.7.0 (auto-installs if missing)
- 📝 **Invocation tracking**: captures the command for audit/telemetry

Works globally once installed to your PowerShell modules path.

## Quick Start

```powershell
# Import module
Import-Module psst

# Run tests
psst                                  # Run all tests
psst foundation                       # Run foundation tests
psst smoke                            # Run smoke tests (by tag or filename)
psst integration                      # Run integration tests (by tag)
psst 01 03                            # Run multiple test groups
psst -Output Minimal                  # Run all with minimal output
psst -Record -Note 'what changed'     # Full regression + prepend summary to TESTING.md
```

## Mandatory usage policy (2026-08-14)

**Always run tests through `psst`, never invoke Pester directly** — except to diagnose `psst` itself, or to diff behavior when validating a brand-new test against both paths. This isn't a style preference: `psst`'s fuzzy tiering + bordered pass/fail/skip summary is what keeps AI-assisted TDD cheap — an agent reads one summary block instead of writing custom Pester-output parsing, so token spend and debug-rabbit-hole risk both go down.

**Full regression before/after every handoff is mandatory** — run bare `psst` (no filter) at the start and end of a session touching this repo, not just the targeted subset you were working on. A targeted `psst <pattern>` run during active development is fine; it is not a substitute for the full-regression gate at handoff boundaries.

**Record the final run before every commit** — `psst -Record -Note '<what changed / expected result>'` prepends the summary to the top of `TESTING.md`. Red runs are recorded too; the log is the evidence, not a pass gate.

**Known gap:** `psst` does not yet evaluate code coverage (no `-CodeCoverage` passthrough) — see ROADMAP.md and issue #7. A green `psst` run means the tests that exist passed, not that the code is fully covered.

## Installation

### Global Installation (Recommended)
From a clone of this repo:

```powershell
.\Install-psst.ps1            # -> <MyDocuments>\PowerShell\Modules\psst\<version>
.\Install-psst.ps1 -Force     # reinstall the same version
(Get-Module psst).Version     # verify
```

The version comes from `psst.psd1`. Versions install **side by side**, so a `dev` build (e.g. 0.6.0) can sit next to the released one:

```powershell
Import-Module psst                          # highest installed version
Import-Module psst -RequiredVersion 0.5.0   # pin until the new version is merged
Import-Module psst -Force                   # other open sessions: pick up an update
```

To test a branch without installing, import the working copy: `Import-Module .\psst.psd1 -Force`.

### Cold start (fresh host or pipeline)
Windows ships Pester 3.4.0; psst needs >= 5.7.0. Every entry point handles that: `Install-psst.ps1`, `tools/Test-Psst.ps1`, and a plain `Import-Module psst` all run `tools/Install-PsstPrereqs.ps1`, which installs Pester from PSGallery if it is missing. Nothing extra is needed in a pull-and-go pipeline:

```powershell
git clone https://github.com/wwwizards/psst.git     # full clone: the compat parity test needs tag v0.5.0
Import-Module ./psst/psst.psd1                       # installs Pester >= 5.7.0 on first use if needed
# or: pwsh -NoProfile -File psst/Install-psst.ps1 -NoImport   # install the module for the user
pwsh -NoProfile -File psst/tools/Test-Psst.ps1       # optional self-test
```

`Install-PsstPrereqs.ps1 -CheckOnly` reports without installing (exit 2 if missing). Locked-down or offline hosts: set `PSST_NO_AUTOINSTALL=1` so import fails with instructions instead of installing, copy a Pester >= 5.7.0 folder into a path in `$env:PSModulePath`, and use `Install-psst.ps1 -SkipPrereqs`.

### Add to Profile (Auto-Load)
Add to your `$PROFILE` to make `psst` available in every session:

```powershell
# Add this line to $PROFILE
Import-Module psst
```

Now you can just type `psst` from any directory!

## Features

✅ **Category-Based Selection** - Run tests by type: `smoke`, `integration`, `unit`, `sanity` (v0.5.0)
✅ **Fuzzy Pattern Matching** - Type `smoke` instead of full path  
✅ **TESTING.md Run Log** - `-Record` prepends each summary, newest first (v0.6.0)  
✅ **Network Context Telemetry** - Opt-in public IP, VPN, NAT for audit trail (v0.5.0; opt-in since v0.6.0)  
✅ **Auto-Discovery** - Finds all `*.Tests.ps1` files automatically  
✅ **Colored Summary** - Beautiful bordered test tables  
✅ **Auto-Install Pester** - Checks and installs Pester if missing  
✅ **CI/CD Friendly** - Exit code returned and set in `$LASTEXITCODE`; PassThru support  
✅ **Multi-Pattern** - Run multiple test groups at once  
✅ **Exclude Filters** - Skip archive folders automatically  

## Usage Examples

### Development Workflow
```powershell
# Quick smoke test before commit
psst smoke -Output Minimal

# Run cloud-dependent integration tests
psst integration                     # Only tagged Integration tests

# Test the phase you're working on
psst 03                              # Host pool tests
psst azure cost                      # Cloud cost/budget tests (OR filter on tags)

# Multiple test groups
psst foundation security cost

# Full regression
psst
```

### CI/CD Integration
`psst` returns `0`/`1` and sets `$LASTEXITCODE`. A run fails if any test, block (e.g. `BeforeAll`) or test file fails. Never put `exit` inside the module; exit from the caller:

```powershell
# One-liner for hooks, Jenkins, scheduled tasks
pwsh -NoProfile -Command "Import-Module psst; exit (psst -Quiet -Output Minimal)"

# Get detailed results
$result = psst -PassThru
Write-Host "Passed: $($result.PassedCount)/$($result.TotalCount)"
if ($result.Result -eq 'Failed') { exit 1 }
```

### GitHub Actions
```yaml
- name: Run Tests
  shell: pwsh
  run: |
    Import-Module psst
    exit (psst -Output Minimal)
```

### Recording runs in TESTING.md (`-Record`)
```powershell
psst -Record -Note 'v1.2 fixed the cache key; expect all green'
psst -Record -RecordPath docs\TESTING.md     # relative to -RootPath
```

Entries go directly under a `<!-- psst:runs -->` marker, newest first. A title or methodology header above the marker stays on top. If the file is missing, it is created; if it has no marker, one is added under its `#` title. Files are written as UTF-8 without a BOM. Example entry:

```markdown
## 2026-12-04T10:15:02-05:00 · FAIL · 95% (19/20)
- cmd: `psst -Record` · root: `psst` · mode: ON
- psst 0.6.0 · Pester 6.2.0 · pwsh 7.4.22
- note: what changed / expected result
  > Tests Passed: 19, Failed: 1, Skipped: 0, NotRun: 0
  > Duration: 30.14s
  > TEST SUMMARY: 95%
- failed:
  - [psst.unit.Tests.ps1] Add-PsstRecord.keeps an existing H1 title on top
```

## Pattern Matching

psst supports **two ways** to categorize and run tests:

### 1. Category Tags (Recommended)
Add `-Tag` to your `Describe` blocks for flexible, multi-category tests:

```powershell
Describe "My Feature Tests" -Tag 'Integration','Phase03' {
    It "should work" { $true | Should -Be $true }
}
```

Then run by category:
```powershell
psst integration          # Runs all tests tagged 'Integration'
psst smoke                # Runs all tests tagged 'Smoke'
psst unit                 # Runs all tests tagged 'Unit'
psst phase07              # Runs all tests tagged 'Phase07'
```

![alt text](image-1.png) 
~[image source](https://www.geeksforgeeks.org/software-testing/software-testing-basics/) (great article...)

![alt text](image-2.png) [What Is Smoke Testing in Software QA Testing?](https://devtorium.com/blog/what-is-smoke-testing-in-software-qa-testing/)

**Why tags?** 
- ✅ Multiple categories per file (e.g., both `Smoke` and `Phase03`)
- ✅ Selective test execution within a file
- ✅ Keep existing filename conventions
- ✅ Industry-standard Pester feature

### 2. Filename Matching
Name tests descriptively and psst will fuzzy-match:

| You Type | It Matches |
|----------|------------|
| `psst 01` | All tests in `01-*` folders |
| `psst foundation` | `foundation.Tests.ps1` |
| `psst hostpool` | `hostpool.Tests.ps1` or `*hostpool*.Tests.ps1` |
| `psst smoke` | `precommit-smoke.Tests.ps1` or tests tagged `Smoke` |
| `psst security` | Any test file with "security" in name |
| `psst cost` | `cost-budget.Tests.ps1` |
| `psst` | Everything! |

Patterns are **case-insensitive** and use **wildcard matching** (`*pattern*`).

### Psst-OOB Default Categories (Tag Mapping)
| Category | Tag | Use Case |
|----------|-----|----------|
| `smoke` | `Smoke` | Fast precommit checks (syntax, headers, basic validation) |
| `integration` | `Integration` | Cloud-dependent tests (APIs, infra) |
| `unit` | `Unit` | Isolated, fast unit tests (no external dependencies) |
| `sanity` | `Sanity` | Basic health checks after deployment |
| `cost` | `Cost` | Budget/SKU/pricing validation (pair with domain tags) |
| `azure` | `Azure` | Azure-specific tests (pair with other tags like `Cost`) |
| `other` | Exclude standard tags | Catch-all for tests outside the standard QA tags |

Notes:
- Multiple categories are combined with OR semantics. Example: `psst azure cost` runs tests tagged `Azure` OR `Cost`.
- `other` uses ExcludeTag under the hood to skip standard QA tags (`Smoke`,`Integration`,`Unit`,`Sanity`,`Cost`,`Azure`). This selects untagged or project-specific-tagged tests.
- **Fallback behavior**: If no files match by name, psst falls back to tag-only filtering and discovers all test files with matching tags.

## Parameters

### `-RootPath`
Root directory to search for tests. Defaults to current directory.

### `-Patterns`
Array of patterns to match. Defaults to `'ALL'`.
```powershell
psst 01                              # Single
psst 01 03 smoke                     # Multiple (OR logic)
```

### `-Output`
Pester verbosity: `None`, `Minimal`, `Normal`, `Detailed`, `Diagnostic`

### `-PassThru`
Return full Pester result object for programmatic use

### `-ExcludePattern`
Glob pattern to exclude (default: `'*\archive\*'`)

### `-Quiet`
Suppress custom summary table (only show Pester's built-in output)

### `-Record` / `-RecordPath` / `-Note`
Prepend the run summary to `TESTING.md` (or `-RecordPath`, relative to `-RootPath`), with an optional note

### `-NetworkContext`
Opt in to public IP / VPN / NAT in the footer and telemetry (same as `$env:PSST_NETCTX='ON'`)

## Environment Variables

| Variable | Default | Effect |
|---|---|---|
| `PSST_MODE` | `ON` | `OFF` = pure Pester passthrough. The legacy name `PSST` is still honored; `PSST_MODE` wins if both are set. |
| `PSST_NETCTX` | off | `ON` = same as `-NetworkContext` |
| `PSST_TENANT` | `local` | Telemetry tenant label (only if `Write-TelemetryEvent` is loaded) |
| `PSST_PROJECT` | leaf of `-RootPath` | Telemetry project label |
| `PSST_COMPAT` | off | `0.5` = v0.5.0 output contract for consumers that can't change yet (see below) |

## Upgrading consumers from v0.5.0 (`PSST_COMPAT`)

v0.6.x changes what some consumers may depend on: the exit rule (failing blocks/files and zero-test runs now fail), `Total Tests` (excludes tag-filtered tests), summary lines (`Root:`, `Not run:`, ISO time), selection wording, opt-in network context and telemetry labels.

Set one machine-level variable on hosts whose scripts parse psst output, and they keep the v0.5.0 contract with no code changes:

```powershell
[Environment]::SetEnvironmentVariable('PSST_COMPAT', '0.5', 'Machine')   # or 'User'
```

With `PSST_COMPAT=0.5` psst reproduces v0.5.0: summary layout and `dd/MM/yyyy` time, exit `1` only for failed tests, `Total` = Pester `TotalCount`, original selection wording, folder arguments stay name patterns, network context always on, and telemetry `Phoenix-CPAs` / `VDI-Manager` / `smoke` with `[TELEMETRY DEBUG]` lines (`PSST_TENANT`/`PSST_PROJECT` still override). The "Failed tests:" list uses v0.5.0's own lookup and `[file] | Describe | Context | Name` line format, too. A test runs the released `v0.5.0` tag next to compat mode and checks that the summary blocks match line by line, apart from the echoed command and the timestamp. Return values and `-PassThru` are unchanged in both modes; `-Record` still works. Remove the variable once the consumer is migrated.

## Troubleshooting: psst Mode Toggle

If you suspect psst's intelligence (fuzzy matching, tag filtering, telemetry) might be causing issues, you can **disable it** temporarily using the `PSST_MODE` environment variable:

```powershell
# Disable psst intelligence (pure Pester passthrough)
$env:PSST_MODE = 'OFF'
psst smoke                           # Runs with default Pester, no psst logic

# Re-enable psst intelligence
$env:PSST_MODE = 'ON'
psst smoke                           # Back to normal psst behavior

# Or inline for one-off testing
$env:PSST_MODE='OFF'; psst integration
```

**When `PSST_MODE = 'OFF'`:**
- ❌ No fuzzy pattern matching
- ❌ No tag filtering or category mapping
- ❌ No network context telemetry
- ✅ Pure `Invoke-Pester` on all discovered `*.Tests.ps1` files, with a plain summary (and `-Record` still works)

**Visual indicator:** psst displays its mode at startup:
```
⚙️  TESTING in psst mode: ON
Invoking Extended Test Intelligence...
```

**Default:** Mode is `ON` unless explicitly set to `OFF`.

## Requirements

- PowerShell 7.0+
- Pester >= 5.7.0 (auto-installs if missing)

## Telemetry & Network Context (opt-in since v0.6.0)
With `-NetworkContext` or `$env:PSST_NETCTX='ON'`, psst captures the following. If `Get-NetworkContext` is available (from `common-library.ps1`) it is used; otherwise psst falls back to `https://icanhazip.com` for the IP only. Without the opt-in, psst makes **no outbound calls**.
- **Public IP**: Operator's effective public IP address
- **VPN Detection**: Heuristic detection of VPN adapters (Cisco, GlobalProtect, WireGuard, etc.)
- **NAT Detection**: Compares local private IP vs public IP to detect NAT/PAT

Telemetry is displayed in the test summary footer:
```
  - ip:  203.0.113.10
  - nat: yes
  - vpn: detected
```

If `Write-TelemetryEvent` (psstel) is loaded, each run also writes a telemetry event labelled with `PSST_TENANT` / `PSST_PROJECT` and the requested categories as the phase.

## Version History
- **v0.6.3** (2026-12-04) - cold start: Pester >= 5.7.0 installed before import; `.HANDOFF/`
- **v0.6.2** (2026-12-04) - `PSST_COMPAT=0.5` keeps the v0.5.0 output contract for consumers that can't change yet
- **v0.6.1** (2026-12-04) - folder argument becomes `-RootPath`; "NO TESTS RAN" fails the run; Total excludes tag-filtered tests; ISO time in summary
- **v0.6.0** (2026-12-04) - `-Record` TESTING.md run log, `$LASTEXITCODE` and block/container failures, opt-in network context, `PSST_MODE`, side-by-side installer, self-tests
- **v0.5.0** (2025-11-14) - **Category-based testing** via Pester tags (`smoke`, `integration`, `unit`, `sanity`), network context telemetry, VPN/NAT detection, Pester >= 5.7.0 dependency
- **v0.4.0** (2025-11-04) - Rebranded to psst, removed alias, auto-install Pester, global installation ready
- **Previous** (as PesterTester) - v1.1.0, v1.0.1, v1.0.0

## Roadmap

### Planned Enhancements (tracked as GitHub issues)
- [ ] Infer category from filename tier `<Subject>.<tier>.Tests.ps1` (#6, v0.7.0)
- [ ] `-CodeCoverage` passthrough (#7, v0.7.0)
- [ ] pyst parity: same summary + `--record TESTING.md` (#9, v0.8.0)
- [ ] Parallel test execution support (`-Parallel`)
- [ ] Watch mode: rerun tests on file changes (`-Watch`)
- [ ] ~~Test tags/categories filtering (`-Tag`, `-ExcludeTag`)~~ ✅ **SHIPPED in v0.5.0**
- [ ] ~~Self-install command (`Install-psst`) for frictionless setup~~ ✅ **v0.6.0** (version-aware, side-by-side)
- [ ] ~~CI exit codes~~ ✅ **v0.6.0** (`$LASTEXITCODE`, `exit (psst)`)

### Future Enhancements (Nice-to-Haves)
- [ ] Test file caching for faster discovery on large repos
- [ ] Custom test ordering and grouping
- [ ] Test history and flaky test detection
- [ ] Interactive test selector (Out-GridView)
- [ ] Support for other test frameworks (PSKoans, etc.)
- [ ] PowerShell Gallery publication
- [ ] Cross-platform path handling improvements
- [ ] Better error messages for common issues

*See `TECH-DEBT-psst-Standardization.md` for standardization roadmap (replacing Invoke-Pester with psst across all deploy scripts).*

## License
MIT License - Feel free to use in your projects!

## Author
**Joe Negron** <Joe@LogicWizards.NYC>  
**Logic Wizards** <LogicWizards.NYC>

## Related Tools
- **clipd** - Clipboard directory listing tool
- More Logic Wizards tools at: https://LogicWizards.NYC

---

**Pro Tip**: Combine with `clipd` to quickly share test results!
```powershell
psst | Out-String | Set-Clipboard
```

# APPENDIX: 
## Types of QA Testing

**Quality Assurance** (QA) testing ensures that software meets specified requirements and functions as expected. Various types of QA testing are employed depending on the purpose, scope, and approach. Below are the most common types of QA testing:

**Unit Testing** focuses on testing individual components or functions of the software in isolation. It ensures that each unit works as intended before integration.

**Integration Testing** evaluates the interaction between different modules or components. It identifies issues such as data flow problems or interface mismatches when components are combined. ![integration tests Venn Diagram](image.png) 


**End-to-End Testing** verifies the entire application workflow from start to finish, simulating real-world user scenarios to ensure all components work together seamlessly.

**Manual Testing** involves human testers interacting with the software to identify bugs and usability issues. It is particularly useful for exploratory, ad hoc, and usability testing.

**Automation Testing** uses tools and scripts to execute test cases automatically, improving efficiency and accuracy while reducing manual effort.

**Performance Testing** assesses the application's responsiveness, stability, and scalability under various conditions, including load and stress scenarios.

**Regression Testing** ensures that recent code changes do not introduce new bugs or break existing functionality. It is often automated for efficiency.

**Compatibility Testing** verifies that the application functions correctly across different devices, browsers, operating systems, and environments.

**Accessibility Testing** evaluates whether the software is usable by individuals with disabilities, focusing on features like screen readers, keyboard navigation, and color contrast.

**Smoke Testing** checks the basic functionality of the application to determine if it is stable enough for further testing.

**Sanity Testing** validates specific functionalities after minor changes or bug fixes to ensure they work as expected.

**Box Testing**
- **White Box** examines the internal structure and logic of the code, while
- **Black Box** focuses on testing the software's functionality without knowledge of its internal workings.

**Functional Testing** ensures that the application's features work according to specified requirements, often using test cases for validation.

**Visual Testing** verifies the user interface's appearance, layout, and consistency across different screen resolutions and devices.

**User Acceptance Testing (UAT)** is the final phase where end-users validate the software to ensure it meets their requirements and expectations.

Each type of QA testing plays a crucial role in ensuring software quality, and the choice of testing depends on the project's requirements and goals.

#### Common QA Strategies:

- **Big Bang Approach:** integrates all components & tests at once.
- **Incremental Approach**: integrate & tests components in logical groups.
Incremental testing can be performed using:
- **Bottom-up Approach:** test smaller components first; then larger ones.
- **Top-down Approach:** test BIG components first from a high level; then smaller ones until you get into the weeds and/or rabbit-holes.
- **Sandwich Approach:** combination of top-down and bottom-up.