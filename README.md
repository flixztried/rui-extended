# RUI Extended

Custom ROM for Realme 7 Pro (RMX2170 / `atoll`) based on stock Realme UI 3.0 (Android 12).

Built on the [UN1CA](https://github.com/salvogiangri/UN1CA) philosophy: the repo is the
build system, the firmware is raw material, every modification is a scripted, reproducible
step.

## Build

```bash
./setup.sh                    # one-time setup
./build.sh                    # full build
```

Set `ENABLE_DEBLOAT=1` in `config.sh` only after `03_smali_patch.sh` has been verified
bootable.
