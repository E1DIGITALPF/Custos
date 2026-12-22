# Changelog

## [1.4.0](https://github.com/E1DIGITALPF/Custos/compare/v1.3.3...v1.4.0) (2026-12-22)


### Features

* show the app version and publish the APK with each release ([#22](https://github.com/E1DIGITALPF/Custos/issues/22)) ([b2eb714](https://github.com/E1DIGITALPF/Custos/commit/b2eb7144f11ac3dcb00fab758e18ea939cb53a7f))

## [1.3.3](https://github.com/E1DIGITALPF/Custos/compare/v1.3.2...v1.3.3) (2026-12-22)


### Bug Fixes

* leave time to type the recovery phrase in hostile mode ([#20](https://github.com/E1DIGITALPF/Custos/issues/20)) ([2029d18](https://github.com/E1DIGITALPF/Custos/commit/2029d18c59c4835f04a154afdb3570ee01f32ab1))
* stop false alerts at boot ([#19](https://github.com/E1DIGITALPF/Custos/issues/19)) ([0e6b70d](https://github.com/E1DIGITALPF/Custos/commit/0e6b70de8bde889c06729c4de65bf303c8f7b2be))
* stop the ADB neutralizer from killing Custos itself ([#17](https://github.com/E1DIGITALPF/Custos/issues/17)) ([6b74353](https://github.com/E1DIGITALPF/Custos/commit/6b74353cff20cc0e2250847ce75c54738731fa88))

## [1.3.2](https://github.com/E1DIGITALPF/Custos/compare/v1.3.1...v1.3.2) (2026-12-21)


### Documentation

* de-duplicate v1.3.1 changelog entries ([#15](https://github.com/E1DIGITALPF/Custos/issues/15)) ([3e484a2](https://github.com/E1DIGITALPF/Custos/commit/3e484a233421c4c67175aad72002adfab1e63a50))

## [1.3.1](https://github.com/E1DIGITALPF/Custos/compare/v1.3.0...v1.3.1) (2026-12-21)


### Bug Fixes

* replace bash arrays with POSIX sh in device scripts ([122c544](https://github.com/E1DIGITALPF/Custos/commit/122c544ccc390fe5c95c4a1041ae4fe3ab6b16ad))
* detect volume/power key presses in panic trigger ([3107e6f](https://github.com/E1DIGITALPF/Custos/commit/3107e6ff4e6497a49ece4bc7e3840bc812aea191))
* narrow and clean install/action UI output ([db1acf1](https://github.com/E1DIGITALPF/Custos/commit/db1acf1be33cd368542300d17e8c90789574e0d5))
* keep trigger monitors alive by detaching them at boot ([20b3a62](https://github.com/E1DIGITALPF/Custos/commit/20b3a6274708efef95d5e49270ccd9ec74fda707))
* make recovery fully restore in place (airplane mode, one-shot validate) ([4eea749](https://github.com/E1DIGITALPF/Custos/commit/4eea7490e5b8b8c3ee737e178ec81ed77e63694e))
* portable mkdir lock for ADB/USB defense (flock/fd-200 aborts Magisk shell) ([91f5aec](https://github.com/E1DIGITALPF/Custos/commit/91f5aec0ff2f791dd171a9e2bb9feb4d2679d5bc))
