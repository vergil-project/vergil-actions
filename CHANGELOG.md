# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/)
and this project adheres to [Semantic Versioning](https://semver.org/).

## [2.1.111] - 2026-12-09

### Documentation

- align the mermaid override with the reference (#1553) (#1554)

### Features

- report the CDN and origin headers for each file (#1556)

## [2.1.110] - 2026-12-09

### Features

- remove the deprecated run-codeql input (#1549)

## [2.1.109] - 2026-12-09

### Bug fixes

- fail the version-bump gate when a version cannot be read (#1539)

### Chores

- sync the managed files with the released templates (#1545)

### Features

- resolve the container prefix with vrg-container-prefix (#1544)

### Refactoring

- drop mypy from the python typecheck evidence (#1543)

## [2.1.108] - 2026-12-08

### Documentation

- bring the docs site to the navigation standard (#1529)
- add the Mermaid fence and pinned runtime to the docs site (#1532)
- add the cd-docs page (#1531) (#1533)

### Features

- remove the CodeQL scanner and its action (#1534)

## [2.1.107] - 2026-12-04

### Chores

- sync the managed files with the released templates (#1517)

### Features

- add the reusable daily docs coverage workflow (#1523)
- run the docs navigation check in PR CI and the docs deploy (#1524)

## [2.1.106] - 2026-12-02

### Bug fixes

- accept the read-only audit's incomplete exit in inactive-workflows (#1513)

### Chores

- bump image tags
- sync the managed files with the released templates (#1512)

### Documentation

- align the rust test row in the reports.sh header table (#1510)

## [2.1.105] - 2026-12-01

### Features

- add the python/build evidence entry (#1504)

## [2.1.104] - 2026-11-30

### Bug fixes

- sign rpms with the gpg on PATH (#1500)

### Documentation

- document the base image of package-sign and build-index (#1499)

## [2.1.103] - 2026-11-30

### Bug fixes

- run package-sign in the base container (#1491)
- run build-index in the prefixed base image (#1492)

### CI

- add the bare apt check to validate-custom (#1494)
- add a design-guard job that evidence asserts (#1493)

## [2.1.102] - 2026-11-29

### Features

- report the inactive-workflow finding to the operations queue (#1474)
- coalesce rollup runs by parent epic (#1476)
- check for workflows disabled for inactivity org-wide from <owner>/.github (#1477)

## [2.1.101] - 2026-11-29

### Bug fixes

- retire the VRG_EPIC_SWEEP flag (#1470)

## [2.1.100] - 2026-11-29

### Features

- pass VRG_AUTOMATION_APP to the reconcile step (#1466)

## [2.1.99] - 2026-11-28

### Bug fixes

- keep each run attempt's evidence through a re-run (#1458)

### Chores

- sync the managed files with the released templates (#1457)
- sync the managed files with the released templates (#1461)

### Documentation

- describe the App-key secret routes as built (#1447)
- show the automation-environment secret routes on the release and ops pages (#1448)
- show CARGO_REGISTRY_TOKEN in the cross-org release examples (#1455)

### Features

- stage the vrg-validate gate tool transcripts into the quality evidence (#1456)

### Refactoring

- read the not-bootstrapped skip from the vrg-validate record (#1449)

## [2.1.98] - 2026-11-25

### Bug fixes

- attach a missing CI evidence bundle on a re-run of a published release (#1440)

### Chores

- sync the managed files with the released templates (#1438)

## [2.1.97] - 2026-11-24

### Bug fixes

- refuse an empty App key input by name before the token mint (#1434)

## [2.1.96] - 2026-11-24

### Bug fixes

- declare upstream-refresh's App keys optional and check them in the jobs that read them (#1429)

### Documentation

- show secrets: inherit for same-org cd-docs callers and where ops-report files its issue (#1427)

## [2.1.95] - 2026-11-24

### CI

- run the shared unattended jobs as the App (#1417)

### Features

- the daily agent audit (#1416)

## [2.1.94] - 2026-11-24

### Bug fixes

- leave a not-bootstrapped leg's tools out of its gate's evidence.json (#1407)

### CI

- read the automation App secrets from the automation environment (#1398)
- run the smoke harnesses nightly and report failures to the operations queue (#1401)

### Chores

- sync the managed files with the released templates (#1397)

### Documentation

- document the secret environments check (#1402)
- place the App keys in the automation environment (#1404)

### Features

- add the reusable daily agent audit workflow (#1409)

## [2.1.93] - 2026-11-23

### Bug fixes

- grant the update token Actions read for the automation environment (#1392)

### CI

- read the automation App secrets from the automation environment (#1389)

### Documentation

- name the publish command, order and consumers (#1391)
- say a cpp caller without the Conan token fails the audit (#1390)

## [2.1.92] - 2026-11-23

### Features

- report every shared unattended job to the operations queue (#1380)

## [2.1.91] - 2026-11-23

### Bug fixes

- skip the Python dev install on a repo not bootstrapped yet (#1367)
- accept a proved not-bootstrapped gate skip in evidence report staging (#1373)

### Documentation

- move the remaining cron examples to the fleet's current hours (#1281)
- fix the markdownlint errors in the Scorecard snapshots (#1287)
- drop the Dependabot itemized-report, self-homed sweep and GHAS-condition passages (#1372)
- list the release tag token step in the Requested permissions table (#1374)

### Features

- add the ops-report action and optional App secrets (#1376)

## [2.1.90] - 2026-11-23

### CI

- pass the trusted authors into the jobs that read content (#1359)
- check the trusted-authors variables in the daily config audit (#1360)

## [2.1.89] - 2026-11-22

### CI

- give only same-repo release heads the full matrix (#1354)

### Refactoring

- drop the private-repo SARIF paths and every actions: read (#1355)

## [2.1.88] - 2026-11-20

### Documentation

- document the tag creation rule, host install and detect.sh after the uv install (#1344)

### Features

- stop creating develop-vX.Y.Z tags and delete the unused cliff configs (#1345)

## [2.1.87] - 2026-11-19

### Bug fixes

- pin uv 0.13.9 and require a released Python 3.15 for vergil-tooling (#1333)

## [2.1.86] - 2026-11-19

### Bug fixes

- remove early-exit pipes under pipefail and guard against them (#1326)

## [2.1.85] - 2026-11-19

### Features

- install vergil-tooling from one release commit with uv (#1320)
- install the driver vergil-tooling from one release commit (#1321)
- push release tags with the automation App token (#1322)

## [2.1.84] - 2026-11-19

### Features

- stage the TypeScript license report (#1311)

## [2.1.83] - 2026-11-18

### Documentation

- name all four languages the toolchain-assert tests cover (#1306)

### Features

- assert the TypeScript leg's Node major (#1304)

## [2.1.82] - 2026-11-18

### Documentation

- a [ci].versions pin is required only for a multi-family window (C++), not TypeScript (#1292)
- point the smoke workflow's only-system comment at the documented exemptions (#1296)

### Refactoring

- remove the cutover install switch from container jobs (#1300)

## [2.1.81] - 2026-11-17

### Documentation

- describe the separate develop and main CI gates rulesets (#1289)

## [2.1.80] - 2026-11-17

### Bug fixes

- give the install-tooling suite's CI-only reason its real cause (#1227)

### CI

- key the CD concurrency group by branch (#1277)
- run vergil-actions CI on the prod container images (#1282)

### Documentation

- document the App secrets as org secrets, not per-repository (#1272)
- move the example ops.yml cron to the 01:xx UTC hour (#1276)

### Features

- name --python 3.15 on every vergil-tooling install and sync (#1283)

## [2.1.79] - 2026-11-17

### Features

- run ops-upstream-refresh as prepare and publish jobs across the key boundary (#1267)

## [2.1.78] - 2026-11-16

### CI

- drop the semgrep extra-config copy of the cpp and typescript rulesets (#1253)

### Documentation

- use the versioned /latest/ path in links to the docs site (#1254)

### Features

- derive lint and typecheck evidence per language and require the reports (#1251)
- release TypeScript repos (#1261)
- run the BUILD check in the quality workflow (#1262)
- stage TypeScript test, audit, lint and typecheck reports (#1263)

## [2.1.77] - 2026-11-16

### CI

- run the eight yq-dependent action suites in local validation (#1245)

### Chores

- sync the managed files with the released templates (#1244)

### Documentation

- reduce the superseded development pages to pointers at the docs site (#1238)
- document the five rulesets, diff exit codes and the nightly update (#1239)
- list ci/evidence/reports in the indexes and correct the stale extension points (#1242)

## [2.1.76] - 2026-11-15

### Documentation

- describe the Rust assertion in the actions index and the assert page's intro (#1232)

### Features

- require junit.xml and list cargo-nextest for the rust test gate (#1234)

## [2.1.75] - 2026-11-15

### Bug fixes

- run the action test suites in vrg-validate (#1224)
- name the security gate's scanners in its evidence tools (#1226)

### CI

- bound build-index with a 60-minute timeout (#1225)

### Documentation

- name prod-base as the validation image and use vrg-container-docs (#1104)
- say Ubuntu, not Debian, in install.sh's header comment (#1152)

## [2.1.74] - 2026-11-14

### Bug fixes

- stage each language's test and audit reports for CI evidence (#1218)
- keep a released site's default version on a develop deploy (#1219)

## [2.1.73] - 2026-11-14

### Bug fixes

- make every test script executable and check the mode in validation (#1204)
- run the four unwired test suites in CI and check every suite is run (#1207)

### CI

- move the nightly ops cron to the 01:xx UTC hour (#1200)

### Chores

- set the executable bit on automation-env.test.sh (#1203)

## [2.1.72] - 2026-11-14

### Bug fixes

- set VRG_AUTOMATION_APP only on the github-config update step (#1194)

## [2.1.71] - 2026-11-14

### CI

- run github-config as the automation identity with vrg-github-repo-config update (#1156) (#1186)
- cap the github-config job at 60 minutes (#1188)

### Chores

- sync the managed files with the released templates (#1184)

## [2.1.70] - 2026-11-13

### Features

- assert the Rust leg's toolchain version (#1180)

## [2.1.69] - 2026-11-13

### CI

- add the dispatch-only bypass-probe job to ops-github-config (#1174)

### Documentation

- list mq-rest-admin-project in the automation App table (#1175)

## [2.1.68] - 2026-11-13

### CI

- scope the epic-sweep token and drop the App's security advisories permission (#1169)

## [2.1.67] - 2026-11-13

### Bug fixes

- give the github-config token Contents write so the audit can read merge settings (#1165)

## [2.1.66] - 2026-11-13

### CI

- pin GitHub-hosted runners to ubuntu-24.04 (#1149)
- scope every automation token, add per-job concurrency, and document the App permissions (#1160)

### Documentation

- name Ubuntu packages, both-architecture apt mirrors, and link OS usage (#1151)

## [2.1.65] - 2026-11-11

### Bug fixes

- install the newest release of the pinned line for install-source git (#1145)

## [2.1.64] - 2026-11-11

### Documentation

- describe the retention-first index build order in the header (#1140)

### Features

- make container-prefix a universal tunable, starting with cd-release.yml's package jobs (#1139)

## [2.1.63] - 2026-11-11

### Documentation

- describe package/setup as a toolchain image check, not an installer (#1131)

### Features

- add a container-prefix input to ci-package.yml (#1133)

## [2.1.62] - 2026-11-10

### Chores

- sync the managed .claude/settings.json (#1122)

### Features

- fail fast when the deployed package index is not the one just built (#1125)

### Refactoring

- require a package toolchain image (#1124)

## [2.1.61] - 2026-11-09

### Chores

- bump image tags

### Features

- skip the toolchain install in a managed package toolchain image (#1115)
- install vergil-tooling from its package, and never install uv with pip (#1117)

### Refactoring

- take the driver Python from one action input (#1116)

## [2.1.60] - 2026-11-09

### Bug fixes

- clear the shellcheck findings now that every *.sh file is checked (#1103)
- sync guard.sh with the packaged hook guard shim (#1105)

### Chores

- sync the vergil-managed .gitignore block (#1085)
- sync the vergil-managed .gitignore block (#1093)
- run the package setup driver on Python 3.15 (#1095)

### Documentation

- steering and settings sweep (epic 558) (#1091)
- retire the standards-and-conventions page and AGENTS.md bootstrap guide (#1096)
- sync the template's build/ exception line (#1098)
- describe the vrg-release back-merge bump in place of st-merge-when-green (#1100)

### Refactoring

- remove the Maven Central publish path and Java branches (#1107)

## [2.1.59] - 2026-10-26

### Bug fixes

- retry a scan that errors without a report and report it as a scan error (#1080)

### Documentation

- require quality / evidence everywhere in the required-check docs (#1078)

## [2.1.58] - 2026-10-26

### Bug fixes

- match the per-package check-runtime message in package-runtime.test.sh (#1073)

### Documentation

- describe the runtime check as per package (#1070)

### Features

- run the custom validation stage in PR CI under quality / evidence (#1071)

## [2.1.57] - 2026-10-25

### Features

- add the ops-upstream-refresh reusable workflow (#1063)

## [2.1.56] - 2026-10-25

### Bug fixes

- match uv commands with global options in the uv pin guard (#1055)

### Chores

- sync the vergil-managed .gitignore block (#1053)
- clear the yamllint comments-indentation warning in cd-release.yml (#1058)

### Documentation

- describe the archive drain and orphan pass the sweep now runs (#1044)
- describe the per-org automation App and the ops-github-config workflow (#1046)
- correct ci-security description and container-suffix docs (#1056)

## [2.1.55] - 2026-10-23

### Bug fixes

- build every package cell on the matrix-recorded runtime and check it before signing (#1038)

## [2.1.54] - 2026-10-23

### Bug fixes

- derive single-container job image suffixes from the resolver (#1034)

## [2.1.53] - 2026-10-23

### Bug fixes

- derive the release image suffix from the resolver (#1030)

## [2.1.52] - 2026-10-23

### Bug fixes

- test the warning passthrough with a stub resolver; app multi-pin is fatal (#1023)
- derive the release container tag from the resolver (#1024)

### Chores

- add the report-only dependabot.yml (#1015)

### Documentation

- reflect resolver-driven CI and the removed workflow inputs (#1021)

## [2.1.51] - 2026-10-22

### Bug fixes

- make detect.sh ignore the repo's uv settings with uv run --no-config (#1010)

## [2.1.50] - 2026-10-22

### CI

- pin the docs jobs' uv interpreter source with UV_PYTHON_PREFERENCE=only-system (#1005)

### Features

- fail the nightly ops run on any open Dependabot alert (#1004)

## [2.1.49] - 2026-10-22

### CI

- pin Python legs to the image's interpreter with UV_PYTHON_PREFERENCE=only-system (#995)

## [2.1.48] - 2026-10-22

### Bug fixes

- fail a requested publish whose credential is missing, and drop Ruby (#988)

### Documentation

- link the new action pages and document the setup/vergil and registry-publish changes (#989)

### Features

- derive CI versions through vrg-ci-resolve and assert the running toolchain (#990)

## [2.1.47] - 2026-10-21

### Bug fixes

- emit a clear error when vergil.toml or [dependencies].vergil is missing (#982)

### Documentation

- complete the action index, contributing layout and setup/vergil page (#981)
- fix vergil-tooling doc links, the required-check step, and add missing workflow and action pages (#983)

## [2.1.46] - 2026-10-21

### Chores

- bump image tags

### Documentation

- fix stale contributing guide, ruleset check line and setup link (#974)

## [2.1.45] - 2026-10-21

### Chores

- turn off Claude Code co-author attribution (#961)

### Documentation

- document NO_MKDOCS_2_WARNING in the ci-docs and cd-docs-deploy pages (#959)
- correct the ci-security and required-checks pages to match the current workflows (#967)
- remove the retired standards-compliance action and old ci:/security: check names (#968)

## [2.1.44] - 2026-10-19

### Features

- run the finished-branch sweep nightly in every repo (#955)

## [2.1.43] - 2026-10-19

### Bug fixes

- set NO_MKDOCS_2_WARNING to silence the MkDocs 2.0 banner (#948)

### Chores

- bump image tags

## [2.1.42] - 2026-10-19

### CI

- refuse re-publishing a released package version (#940)

### Documentation

- document secrets: inherit for packaged callers, publish-index and package gates (#938)

## [2.1.41] - 2026-10-08

### Bug fixes

- Azure-first apt mirror list, fail-fast apt and job timeouts for package jobs (#933)

### Features

- tier the package matrix: reduced on feature PRs, full on release PRs (#932)

## [2.1.40] - 2026-10-07

### Bug fixes

- enforce CI-evidence gate explicitly and give language-less quality gates real evidence (#926)

## [2.1.39] - 2026-10-07

### Bug fixes

- upload SARIF without accepted-suppressed results (#921)

### Documentation

- callers must pass secrets: inherit for environment secrets (#918) (#919)

## [2.1.38] - 2026-10-06

### Bug fixes

- stop declaring signing secrets that shadow the package-signing environment (#913) (#914)

## [2.1.37] - 2026-10-06

### Features

- ci-package reusable workflow and package toolchain setup (#904) (#907)
- publish-index reusable workflow (#906) (#908)
- cd-release: package build, main-only signing job, attach, dispatch (#905) (#909)

## [2.1.36] - 2026-09-03

### Documentation

- reflect dynamic version-agnostic CI gates in reusable-workflow docs (#338) (#900)

### Refactoring

- drop deprecated versions/container-tag inputs; vergil.toml is sole source (#338) (#899)

## [2.1.35] - 2026-09-02

### Bug fixes

- output family-routed primary-container-tag for single-container jobs (#338) (#894)

### Refactoring

- drop the hardcoded matrix inputs from ci.yml (#892)

## [2.1.34] - 2026-09-01

### Bug fixes

- ci-quality common job resolves container tag from primary-version (#338) (#887)

## [2.1.33] - 2026-09-01

### Features

- reusable workflows read [ci].versions from vergil.toml (inputs optional) (#338) (#882)

## [2.1.32] - 2026-09-01

### Bug fixes

- evidence gate fails red on a failed/skipped leg (#338) (#878)

### Chores

- sync .gitignore to the canonical baseline (#869)
- sync the vergil-managed .gitignore block (#871)

### Features

- setup action outputs versions + primary-version from vergil.toml (#338) (#877)

## [2.1.31] - 2026-08-24

### Bug fixes

- use python3 from PATH, not /usr/local/bin (#863) (#864)

## [2.1.29] - 2026-08-24

### Bug fixes

- wire a C++ semgrep ruleset that exists (#851) (#852)
- state plainly that semgrep gives no C++ coverage (#853) (#854)

### Chores

- reconcile .gitignore to baseline + add ops.yml (#849) (#850)
- ignore Conan 2 generator output for baseline compliance (#856)

## [2.1.28] - 2026-08-13

### Bug fixes

- provide GH_TOKEN to cd-docs pre-deploy step (#845)

### Documentation

- capture OpenSSF Scorecard as point-in-time snapshot doc (#841)
- update the all-hard-gates CI-evidence example to enforcing (#843)

## [2.1.27] - 2026-08-12

### Bug fixes

- bridge per-matrix report files into test/audit/quality evidence artifacts (#837)

## [2.1.26] - 2026-08-12

### Documentation

- document build-command step at parity with system-packages (#830)

### Features

- promote CI evidence gate to enforcing (#832)

## [2.1.25] - 2026-08-12

### Features

- export NODE_PATH in the build-command step for CI resolution parity (#825)

## [2.1.24] - 2026-08-12

### Features

- add shared/setup/build-command CI step (fail-closed, no retry) (#820)

## [2.1.23] - 2026-08-11

### Documentation

- document CI system-packages setup step (#813)

### Features

- TypeScript support in reusable workflows (#815)

## [2.1.22] - 2026-08-10

### Features

- install declared [container].system-packages on CI test jobs (#808)

## [2.1.21] - 2026-08-05

### Features

- wire CONAN_AUDIT_PROVIDER_TOKEN_CONANCENTER into ci-audit workflow (#803)

## [2.1.20] - 2026-08-05

### Bug fixes

- skip pip's vendored SBOM in fs/image vuln scans (#798)

## [2.1.19] - 2026-08-04

### Features

- route C++ CI to compiler-family images with per-kind cardinality (#793)

## [2.1.18] - 2026-07-24

### Documentation

- explicit CD secrets and semgrep rule-exclusion docs (#788)

## [2.1.17] - 2026-07-13

### Refactoring

- share one harvest across evidence gate and attach (#782)

## [2.1.16] - 2026-07-13

### Bug fixes

- split cd-release evidence into pre-publish gate + post-release attach (#777)

## [2.1.15] - 2026-07-13

### Bug fixes

- pass GH_TOKEN to the docs stage step so evidence links resolve (#772)

### Features

- harvest, attest, and attach CI evidence (warning mode) (#771)

## [2.1.14] - 2026-07-13

### Documentation

- codify the all-hard-gates principle (#765)

### Features

- emit ci-evidence-<gate> artifacts from gate workflows (#764)

## [2.1.13] - 2026-07-09

### Bug fixes

- key first-release no-op off release tags, not missing main (#758)

## [2.1.12] - 2026-07-07

### Bug fixes

- fully-qualify the nested cd-docs reusable ref (#751) (#752)

## [2.1.11] - 2026-07-04

### Chores

- retire standards-compliance linkage gate (#747)

## [2.1.10] - 2026-07-02

### CI

- add on: issues.closed caller for event-driven epic rollup (#738)

### Chores

- relicense to MIT (#740)

### Features

- add reusable ops-epic-sweep reconciliation workflow (#742)

## [2.1.9] - 2026-07-01

### Chores

- ignore .vergil/ tooling scratch dir (#731)

### Features

- add reusable ops-epic-rollup workflow (#733)

## [2.1.8] - 2026-07-01

### Features

- add reusable cd-docs-refresh workflow (#726)

## [2.1.7] - 2026-07-01

### Bug fixes

- name release job "release / release" to match confirm-main gate (#720)

## [2.1.6] - 2026-07-01

### Bug fixes

- deploy un-versioned site when versioning-scheme=none (#714)

### Chores

- point plugin marketplace at main (single released channel, #45) (#712)

## [2.1.5] - 2026-06-10

### Bug fixes

- pull from GHCR mirror with retry; bump to 0.71.0 (#706)

## [2.1.4] - 2026-06-06

### Documentation

- document the actions: read caller contract and rollout policy (#701)

## [2.1.3] - 2026-06-06

### Bug fixes

- grant actions: read and add upload-sarif artifact fallback (#694)

## [2.1.2] - 2026-06-05

### Bug fixes

- gate follows release-model instead of run-release wiring

### Documentation

- describe dynamic cached-image tooling install
- replace vrg-docker-run, fix v1.4 pin and pre-installed claim

## [2.1.1] - 2026-06-04

### Bug fixes

- track @develop for standards-compliance setup ref (#679)

### Chores

- bump vergil pin to v2.1 (#679)

### Documentation

- add v2.0→v2.1 canary design (#679)
- revise v2.0→v2.1 canary design after pushback (#679)
- drop unneeded VERSION bump from canary design (#679)
- expand canary doc scope to full @v2.0 sweep (#679)
- add v2.0→v2.1 canary implementation plan (#679)
- note no-auto-close-keyword PR constraint (#679)
- bump consumer @v2.0 references to v2.1 (#679)

## [2.1.0] - 2026-06-04

### Bug fixes

- treat missing origin/main as a first-release no-op

## [2.0.28] - 2026-06-02

### CI

- add build-only docs verification to PR CI

## [2.0.27] - 2026-06-01

### Bug fixes

- run codeql on bare runner so autobuild has a language toolchain

## [2.0.26] - 2026-05-28

### Bug fixes

- separate language and container-suffix inputs in cd-release.yml

## [2.0.25] - 2026-05-28

### Bug fixes

- revert to Docker-based approach for bare-runner compatibility

## [2.0.24] - 2026-05-28

### Bug fixes

- install uv via setup-uv when not present on bare runners
- use astral-sh/setup-uv@v7 (v8 has no rolling major tag)
- use pip to install uv on bare runners instead of astral-sh/setup-uv

## [2.0.23] - 2026-05-28

### Bug fixes

- run codeql job in container image

## [2.0.22] - 2026-05-28

### Bug fixes

- resolve v2.0.21 breaking changes in release and trivy workflows

## [2.0.21] - 2026-05-27

### Bug fixes

- handle missing primary-language in vergil.toml
- revert internal refs to @develop and replace trivy shell with vrg-trivy-scan
- use local action paths for true self-referencing CI
- run trivy job in prod-base container
- revert trivy action to original inline Docker approach
- use dev container prefix for CI
- eliminate shell injection patterns in action YAML files
- replace Docker orchestration with vrg-trivy-scan direct invocation

### Chores

- remove invalid primary-language from vergil.toml
- remove deprecated version-bump-pr action

### Refactoring

- replace inline shell with vrg-semgrep-scan
- replace inline SARIF evaluation with vrg-sarif-evaluate
- replace inlined Python scripts with vrg-docs-stage and vrg-docs-patch-nav
- replace case-statement command derivation with vrg-ecosystem-resolve
- replace inline validation with vrg-release-validate-inputs
- replace inline sed/grep logic with vrg-freeze-refs
- remove redundant auto-close check already handled by vrg-pr-issue-linkage
- replace inline comparison with vrg-version-divergence
- replace sed TOML parsing with python3 tomllib

## [2.0.20] - 2026-05-27

### Bug fixes

- map go to p/golang and capture scan exit codes

## [2.0.19] - 2026-05-26

### CI

- migrate from git hook to Claude Code hook guard
- add SARIF warning-level enforcement

### Chores

- align shell command policy with upstream template

### Documentation

- address self-review findings in container-suffix spec
- apply pushback findings to container-suffix spec
- add container-suffix defaults implementation plan

## [2.0.18] - 2026-05-25

### Chores

- bump version to 2.0.18

## [2.0.17] - 2026-05-25

### Chores

- bump version to 2.0.17

### Documentation

- sync template with vrg-container-run rename

### Refactoring

- remove version-bump-pr and rolling-tag from release pipeline

## [2.0.16] - 2026-05-23

### Bug fixes

- add missing contents:read permission to security scanner jobs

### Chores

- bump version to 2.0.16

## [2.0.15] - 2026-05-23

### Bug fixes

- guard version-divergence fetch against credential race
- skip Semgrep language ruleset for unsupported languages

### Chores

- bump version to 2.0.15
- add missing container-tag and container-suffix parameters

### Features

- fail CI on CodeQL findings at warning level or above

## [2.0.14] - 2026-05-22

### Bug fixes

- use app token for github-config audit

### Chores

- bump version to 2.0.14

### Documentation

- add design spec for command-injection ruleset expansion

### Features

- add p/command-injection to base config

## [2.0.13] - 2026-05-21

### Bug fixes

- accept container-tag input in ci-audit and ci-test workflows
- sync pre-commit hook with canonical vergil-tooling template

### Chores

- bump version to 2.0.13

## [2.0.12] - 2026-05-21

### Bug fixes

- default container-suffix to 'base' in ci-audit and ci-test

### Chores

- bump version to 2.0.12

## [2.0.11] - 2026-05-21

### Chores

- bump version to 2.0.11

## [2.0.10] - 2026-05-21

### Chores

- bump to 2.0.10 for release retry

## [2.0.9] - 2026-05-21

### Bug fixes

- use correct vrg-github-repo-config command name in ops workflow
- align CLAUDE.md shell policy with canonical template

### Chores

- bump version to 2.0.9
- add label to version selector in site header

## [2.0.8] - 2026-05-20

### Bug fixes

- align CLAUDE.md with canonical consumer template
- add dev-base container to github-config job
- replace hardcoded container images with input-driven prefix
- revert cd.yml overrides and update container prefix docs
- correct container prefix docs for local validation
- replace vergil.toml prefix instructions with vrg-docker-run reference
- correct vrg-docker-run documentation URL

### Chores

- bump version to 2.0.8

## [2.0.7] - 2026-05-19

### Bug fixes

- pass --commit origin/main to vrg-resolve-tracking-issue

### Chores

- bump version to 2.0.6

## [2.0.6] - 2026-05-19

### Chores

- bump version to 2.0.5
- remove redundant vergil-tooling key from vergil.toml
- remove per-repo templates in favor of org defaults
- remove co-authors section, normalize vergil dep to v2.0

### Features

- deploy permission model configuration
- deploy deny rules to project-level settings
- replace title-scanning with deterministic tracking-issue lookup

## [2.0.4] - 2026-05-13

### Chores

- bump version to 2.0.4
- unpin create-github-app-token back to @v3
- rename client-id to app-id for create-github-app-token v3

## [2.0.3] - 2026-05-13

### Chores

- bump version to 2.0.3

### Documentation

- update site docs to post-migration names and v2.0 refs

## [2.0.2] - 2026-05-13

### Bug fixes

- use full action paths in reusable workflows and rename st-* to vrg-*
- use full action path in standards-compliance composite action
- use release/* branch prefix in version-bump-pr (#468)
- migrate from app-id to client-id for GitHub App token (#469)

### Chores

- bump version to 1.5.24

### Documentation

- update workflow README refs to vergil-actions v2.0

### Features

- rename to vergil-actions under vergil-project org (#464)

## [1.5.23] - 2026-05-11

### Chores

- bump version to 1.5.23

### Documentation

- update actions/index.md cross-references for new namespace

## [1.5.22] - 2026-05-11

### Chores

- bump version to 1.5.22
- archive 6 completed plans to docs/plans/completed/

### Documentation

- add design spec for actions/ namespace rationalization (#440)
- expand documentation section in namespace rationalization spec (#440)
- apply pushback review to namespace rationalization spec (#440)
- add implementation plan for actions/ namespace rationalization (#440)
- update action listing to new namespace (#440)
- rename and update action doc pages for new namespace (#440)
- update doc cross-references for new action namespace (#440)
- update nav entries for new action namespace (#440)

### Refactoring

- extract inline logic from reusable workflows into composite actions
- move actions to phase/domain/action namespace hierarchy (#440)
- update local action paths to new namespace (#440)
- update remote action refs to new namespace (#440)
- update action-to-action refs to new namespace (#440)
- rename registry-publish-command input to publish-command (#440)

## [1.5.21] - 2026-05-11

### Bug fixes

- verify tag is resolvable after push, resync if needed

### CI

- rename release caller key to version

### Chores

- bump version to 1.5.21

### Documentation

- add design spec for extracting workflow logic into composite actions
- add permissions note to registry-publish spec
- apply pushback review to extraction spec (#436)
- add implementation plan for extracting workflow logic (#436)
- decouple build audits from registry-publish gate (#436)
- add alignment review for workflow extraction (#436)

### Features

- switch all CI/CD container images from dev- to prod- prefix
- add container-prefix input to all reusable workflows, default to prod

### Refactoring

- align PR and issue templates with standard-tooling

## [1.5.20] - 2026-05-09

### Chores

- bump version to 1.5.20

## [1.5.19] - 2026-05-09

### Bug fixes

- simplify ops-github-config to use default failure notifications

### Chores

- bump version to 1.5.19

## [1.5.18] - 2026-05-09

### Chores

- bump version to 1.5.18

### Documentation

- sweep documentation for consistency with recent changes

### Features

- add ops-github-config reusable workflow (#424)

## [1.5.17] - 2026-05-09

### Bug fixes

- keep release job key until check name registry updates (#383)
- use system Python to avoid venv PATH shadowing (#418)

### Chores

- bump version to 1.5.17

### Documentation

- combine #383 and #387 into single CI/CD workflow convention spec
- add workflow conventions README (#383)
- update site docs for CI/CD namespace convention (#383)
- update documentation for CI/CD workflow convention (#383)
- add design spec for system Python fix (#418)
- move spec to docs/specs/ (#418)

### Features

- rename ci-release.yml to ci-version-bump.yml (#383)
- update workflow name and ci.yml reference for ci-version-bump.yml (#383)
- rename publish-release.yml to cd-release.yml (#383)
- split publish-docs.yml into cd-docs.yml (workflow_call only) (#383)
- rename publish.yml to cd.yml umbrella with docs job (#383)
- add fleet-wide CI/CD workflow convention rollout script (#383)

## [1.5.16] - 2026-05-09

### Bug fixes

- make container-tag a required input in publish-release.yml
- make language/container-tag optional, add registry-publish input
- gate registry-specific steps behind registry-publish input
- use env vars in validation step to avoid expression injection

### Chores

- bump version to 1.5.16

### Documentation

- add implementation plan for registry-publish flag
- add design spec, updated plan, and pushback review for registry-publish flag

## [1.5.15] - 2026-05-09

### Bug fixes

- add GITHUB_PATH for st-* commands in self-install path (#403)

### Chores

- shorten issue template header comments to fit yamllint line-length
- bump version to 1.5.15

### Documentation

- add CI/CD namespace convention design spec (#383)
- move spec to docs/specs/ per project convention
- add CI/CD namespace convention implementation plan (#383)
- add CI YAML standardization design spec (#387)
- add st-* command availability normalization spec (#403)
- address pushback review for st-* normalization spec (#403)
- add st-* command normalization implementation plan (#403)

## [1.5.14] - 2026-05-08

### Bug fixes

- route pre-deploy-command through env var to avoid shell injection
- containerize publish workflows to use dev-base images
- set default shell to bash for containerized publish workflows

### Chores

- prepare release 1.5.11
- bump version to 1.5.12
- add publish section to standard-tooling.toml
- fleet-wide config and workflow cleanup

### Documentation

- add design spec and plan for Docker CI centralization (#378)

### Features

- add publish-docs.yml dual-trigger reusable workflow, delete docs.yml

### Refactoring

- auto-derive release title and notes from repo metadata
- remove domain-specific checkout-common inputs
- use st-version bump instead of regex substitution
- derive all inputs from standard-tooling.toml, zero required caller inputs
- use st-version and auto-derived defaults in bespoke publish workflow

## [1.5.11] - 2026-05-07

### Bug fixes

- remove uv run prefix from st-docker-run invocations

### Chores

- prepare release 1.5.10
- bump version to 1.5.11
- decommission st-validate-local remnants

## [1.5.10] - 2026-05-06

### Bug fixes

- run uv sync in standard-tooling self-install path

### Chores

- prepare release 1.5.9
- bump version to 1.5.10

### Features

- add container-tag input, make common job container overridable
- add container-suffix and container-tag inputs for standards job
- add container-suffix and container-tag inputs for version-bump job

## [1.5.9] - 2026-05-06

### Bug fixes

- complete .venv/bin PATH fix for all st-* invocations and add GHAS required checks

### Chores

- prepare release 1.5.8
- bump version to 1.5.9

## [1.5.8] - 2026-05-06

### Bug fixes

- prepend .venv/bin to PATH before st-validate calls

### Chores

- prepare release 1.5.6
- merge main into release/1.5.7
- prepare release 1.5.7
- bump version to 1.5.8

## [1.5.7] - 2026-05-06

### Chores

- bump version to 1.5.7

## [1.5.6] - 2026-05-06

### Bug fixes

- skip uv tool install when consumer repo is standard-tooling

### Chores

- prepare release 1.5.5
- bump version to 1.5.6

## [1.5.5] - 2026-05-06

### Bug fixes

- install dev dependencies in lint and typecheck jobs
- install dev dependencies in test and audit reusable workflows
- rename step from Install dev dependencies to Install dependencies

### Chores

- prepare release 1.5.4
- bump version to 1.5.5

## [1.5.4] - 2026-05-06

### Bug fixes

- use relative action refs in CI workflows, freeze to tagged refs at publish time

### Chores

- prepare release 1.5.3
- bump version to 1.5.4

## [1.5.3] - 2026-05-05

### Bug fixes

- remove || true from yamllint in ci-quality.yml
- remove || true from markdownlint, hadolint, and actionlint
- fix linter violations exposed by removing || true
- fix markdownlint violations in CI workflow reset design spec
- add safe.directory for container-based CI in version-divergence action
- add safe.directory to setup action for container-based CI
- always install standard-tooling from pinned tag, never skip

### CI

- pass container-suffix to ci-quality for shell language

### Chores

- prepare release 1.5.2
- bump version to 1.5.3

### Documentation

- add design spec for publish and docs workflow rationalization
- apply pushback review to publish/docs rationalization spec
- add implementation plan for publish and docs rationalization
- apply alignment review fixes to publish/docs rationalization plan
- add design spec for CI workflow reset and unified validation
- apply pushback review to CI workflow reset design
- add implementation plan for CI workflow reset
- add st-version as explicit Phase 1 task in CI workflow reset plan
- apply alignment review fixes to CI workflow reset plan and spec

### Features

- implement ci-quality.yml with st-validate dispatch
- implement ci-test.yml with st-validate dispatch
- implement ci-audit.yml with st-validate dispatch
- implement ci-release.yml with st-version version-divergence gate
- add reusable setup/standard-tooling action and use it in all workflows

## [1.5.2] - 2026-05-05

### Bug fixes

- pin astral-sh/setup-uv to v8.1.0

### Chores

- prepare release 1.5.1
- bump version to 1.5.2

## [1.5.1] - 2026-05-05

### Bug fixes

- replace pip install uv with astral-sh/setup-uv
- remove dead st-config.toml fallback from ci-security.yml

### Chores

- prepare release 1.5.0
- bump version to 1.5.1
- align with st-github-config enforcement

### Documentation

- add reusable workflows nav section to mkdocs config
- add reusable workflows overview page
- add ci-security workflow reference page
- add ci-quality workflow reference page
- add ci-audit workflow reference page
- add ci-test workflow reference page
- add ci-release workflow reference page
- update home page for v1.5 reusable workflow redesign
- update getting-started for v1.5 reusable workflow consumption
- update CI gates section for v1.5 reusable workflows
- sweep action reference pages for v1.5 accuracy

### Features

- add p/ci base ruleset and auto-detect p/dockerfile, p/github-actions

## [1.5.0] - 2026-05-04

### Chores

- prepare release 1.4.8
- bump version to 1.4.9

### Features

- add five reusable CI workflows for canonical check names

## [1.4.8] - 2026-05-03

### Bug fixes

- skip language ruleset when not found in registry (#303) (#304)

### Chores

- prepare release 1.4.7
- bump version to 1.4.8
- add memory management policy (#299)
- remove repo-local markdownlint config (standard-tooling#476) (#302)

### Documentation

- remove stale include directives and update docs/repository-standards.md references

## [1.4.7] - 2026-05-01

### Chores

- prepare release 1.4.6
- bump version to 1.4.7
- remove legacy st-config.toml
- update ci.yml install step to read standard-tooling.toml

### Refactoring

- replace pip install with uv tool install and remove guard patterns
- remove runtime tool installs now that dev-base image provides them

## [1.4.6] - 2026-04-30

### Chores

- prepare release 1.4.5
- bump version to 1.4.6
- migrate ci-security.yml install step to standard-tooling.toml

## [1.4.5] - 2026-04-30

### Chores

- prepare release 1.4.4
- bump version to 1.4.5
- strip config sections from repository-standards.md
- read version tag from standard-tooling.toml with st-config.toml fallback

## [1.4.4] - 2026-04-29

### Bug fixes

- self-install standard-tooling when not on PATH

### Chores

- prepare release 1.4.3
- bump version to 1.4.4
- seed standard-tooling.toml

## [1.4.3] - 2026-04-29

### Chores

- prepare release 1.4.2
- bump version to 1.4.3

### Refactoring

- slim to PR-only checks, remove repo-profile and markdown validation

## [1.4.2] - 2026-04-29

### Bug fixes

- install standard-tooling in standards-compliance job (#255)
- add standard-tooling install to local ci.yml standards job (#255)

### Chores

- prepare release 1.4.1
- bump version to 1.4.2
- bootstrap st-config.toml for cache-first docker workflow

### Documentation

- comprehensive documentation review for consistency after v1.4.x changes

## [1.4.1] - 2026-04-28

### Chores

- prepare release 1.4.0
- bump version to 1.4.1
- bump CI action pins: create-github-app-token v3, attest-build-provenance v4
- align local validation with container-based st-docker-run workflow

### Features

- add CI check to reject auto-close linkage keywords in PR bodies

## [1.4.0] - 2026-04-28

### Chores

- prepare release 1.3.3
- bump version to 1.3.4
- bump version to 1.4.0

## [1.3.3] - 2026-04-28

### Chores

- prepare release 1.3.1
- merge main into release/1.3.2
- prepare release 1.3.2
- bump version to 1.3.3
- remove add-to-project.yml workflow
- bump aquasec/trivy from 0.69.2 to 0.70.0

## [1.3.2] - 2026-04-27

### Bug fixes

- use Issues API instead of Search API for tracking-issue lookup

## [1.3.1] - 2026-04-27

### Chores

- prepare release 1.3.0
- merge main into release/1.3.0
- prepare release 1.3.0
- bump version to 1.3.1

### Features

- print findings table to stdout in addition to SARIF

## [1.3.0] - 2026-04-27

### Bug fixes

- inline helper python scripts to fix container-job failure (#204)
- add safe.directory '*' for container workspace ownership (#206)
- use App token throughout publish.yml so freeze-refs commit can be pushed

### Chores

- prepare release 1.2.1
- bump version to 1.2.2
- vendor .githooks gate + .yamllint; clean stale CLAUDE.md refs (#208)

### Documentation

- clarify install paths and verification error (#202)

### Features

- freeze internal @develop refs at tag-cut time

## [1.2.1] - 2026-04-24

### Bug fixes

- use env vars + quoted heredoc in version-bump-pr Update step

### Chores

- merge main into release/1.2.0
- prepare release 1.2.0
- bump version to 1.2.1

### Release

- 1.1.3 (#190)

## [1.2.0] - 2026-04-24

### Chores

- bump version to 1.1.4 (#191)

### Features

- drop auto-merge from version-bump-pr composite (bump 1.2.0) (#193)

## [1.1.3] - 2026-04-23

### Bug fixes

- pin markdownlint-cli@0.41.0, add run-codeql flag (#172) (#173)
- rename dev-docs container references to dev-base (#182)
- stabilize version-bump-pr back-merge and docs-deploy container cwd (#188)

### CI

- remove standard-tooling setup hacks from standards-compliance (#179)

### Chores

- prepare release 1.1.2
- bump version to 1.1.3
- update toolchain dependencies for next development cycle (#162)
- install standard-tooling plugin via marketplace (#165)
- strip CLAUDE.md boilerplate now covered by plugin (#167)
- add .markdownlintignore for auto-generated files (#190) (#170)
- exclude AGENTS.md and CLAUDE.md from markdownlint
- update CLAUDE.md for docker-only standard-tooling (#178)
- ban MEMORY.md usage in CLAUDE.md (#180)

### Features

- add shared publish-release reusable workflow (#163)
- make docs-deploy container-aware (#174)
- adopt git worktree convention for parallel AI agent development (#184)

## [1.1.2] - 2026-03-01

### Bug fixes

- fix version-bump regex and correct VERSION to 1.1.2 (#136)
- create placeholder releases/index.md when no releases exist (#148)
- install Trivy binary directly to avoid setup-trivy cache fallback failure (#152)
- use setup-trivy with cache disabled instead of manual binary download (#153)
- replace aquasecurity GitHub actions with Docker-based Trivy execution (#154)

### Chores

- bump version to 1.1.2
- deploy standardized issue template (#156)

### Documentation

- document run-standards and run-security two-flag pattern (#138)
- add Rust Library to required checks matrix (#142)
- add ci: type-check to required checks matrix (#143)
- update tag protection ruleset docs for rolling tag support (#158)

### Features

- add rolling vX.Y minor tags to tag-and-release action (#149)

## [1.1.1] - 2026-02-26

### Bug fixes

- bootstrap standards documentation
- add autobuild step for compiled language support
- sync shared tooling to v1.0.2
- sync lint scripts from standards-and-conventions (#28)
- pass release notes via env var to prevent shell injection (#44)
- replace mapfile with bash 3.2-compatible alternative (#49)
- set dev as default version when no default exists (#57)
- remove redundant close/reopen cycle (#66)
- update add-to-project action to v1.0.2 (#69)
- resolve event-payload race in version-bump-pr issue linkage (#73)
- add diagnostics to version-bump-pr tracking issue resolution (#81)
- handle missing version on main in version-divergence check (#87)
- search all issue states when resolving bump PR tracking issue (#95)
- add semgrep-language input for Go compatibility (#101)
- preserve severity filter in SARIF output for Trivy scans (#123)
- install pyyaml when mike-command is not mike (#128)
- correct corrupted VERSION file to 1.1.1 (#133)

### CI

- add publish workflow for tag, release, and version bump (#131)

### Chores

- bootstrap standard-actions (#2)
- sync shared tooling to v1.0.5 (#35)
- remove push trigger from CI workflow (#55)
- sync standard-tooling v1.1.4 (#64)
- standardize workflow files (#75)
- remove SonarCloud and Code Climate integrations (#96)
- upgrade CodeQL Action from v3 to v4 (#97)
- add changelog and release notes infrastructure (#104)
- stage changelog and release notes in docs-deploy action (#105)
- reposition Releases in MkDocs nav (#107)
- add tier-1 validation scripts (#113)
- restructure Releases nav with TOC hiding, semver sort, and version injection (#126)
- prepare release 1.1.0
- bump version to 1.1.1

### Documentation

- align standards entrypoint with repo type
- add repository bootstrap guide
- ban MEMORY.md usage in CLAUDE.md (#48)
- ban heredocs in shell commands (#50)
- update CI gate docs to reflect actual state (#56)
- add repository rulesets documentation (#58)
- add branch targeting guidance to rulesets page (#59)
- add branch targeting guidance to rulesets page (#60)
- add repository configuration documentation (#76)
- update SonarCloud documentation with lessons learned and beta status (#83)
- document version matrix for unit and integration tests, add Ruby column, explain duplicate security checks (#88)
- replace stale script references with st-* commands (#94)
- add publish workflow ordering guide (#117)
- fix secret gate example in publish workflow guide (#118)
- add version bump PR guidance to publish workflow guide (#121)

### Features

- add initial composite actions for docs-only detection, standards compliance, and Python setup (#10)
- exempt docs/site from structural markdown checks (#11)
- add CodeQL SAST composite action
- add Trivy and Semgrep composite actions for Tier 2 security tooling
- add shared tooling staleness gate and sync scripts
- add CI workflow, CLAUDE.md, and repository infrastructure (#24)
- add add-to-project workflow for standards project
- add ci and build to allowed conventional commit types (#32)
- add composite action for MkDocs/mike deployment (#33)
- add VERSION file for release automation (#37)
- add reusable composite actions for tag-and-release, version-bump-pr, and version-divergence (#41)
- add category prefixes to CI job names (#45)
- adopt validate_local.sh dispatch architecture (#51)
- add MkDocs documentation site with action reference and CI gate specs (#53)
- migrate to PATH-based standard-tooling consumption (#77)
- add SonarCloud composite action (#82)
- add Code Climate (Qlty) coverage upload action (#84)
- add reusable security and standards workflow (#99)
- add sarif-category input for unique SARIF uploads (#115)
- add trivyignores input for suppressing known-acceptable CVEs (#120)

### Refactoring

- remove commit message validation from CI (#78)
- remove docs-only-detect action and CI special-casing (#111)
