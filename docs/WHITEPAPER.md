# Custos: threat model and design

**Version 2.0 · December 2026 · E1DIGITAL**

This replaces version 1.0, which described protections that the code did not provide. Section 7 lists the corrections.

## 1. The problem

Commercial tools copy data from phones over USB. They use the interfaces that Android offers (ADB, MTP), apps that they install through them, or flaws in the system or the chip. How much they get depends mainly on one thing: whether the phone has been unlocked since it was switched on.

- **Before First Unlock (BFU).** The phone was switched on and the PIN has not been entered. The key to most user data is not in memory.
- **After First Unlock (AFU).** It has been unlocked at least once. The key stays in memory, even with the screen locked.

A phone in daily use is almost always in AFU.

## 2. Threat model

**In scope:** someone who holds the phone for minutes or hours, does not know the PIN, and connects it to a computer or to a commercial tool that uses the standard interfaces.

**Out of scope:**

- Someone who has the PIN, or for whom the owner unlocks the phone.
- Exploits in the kernel, the USB stack, the bootloader or the chip, including those in commercial tools.
- Hardware attacks: chip-off, JTAG, ISP.
- Magisk's safe mode, where the start-up hooks do not run and Custos is therefore off. Panic mode blocks Android's own safe mode.
- Malware that already has root.
- Data in the cloud.
- Hiding that Custos or root is present.

**Assumptions:** file-based encryption, a real PIN or password, and a phone that was not tampered with when Custos was installed.

Root has a cost. It usually needs an unlocked bootloader, which weakens verified boot. On an untouched, updated phone that is turned off in time, the owner may be better protected without root. Custos is for people who already have it.

## 3. Design

| Principle | In practice |
|-----------|-------------|
| Always closed | USB data and ADB are blocked in every state, not only in panic mode |
| One gesture | Panic mode starts with a physical button, without looking at the screen |
| A way back | A phrase, and a timer in case it is forgotten |
| Nothing leaves the phone | No internet permission and no accounts |

### 3.1 States

```
NORMAL ──── small event ────► ALERT ──── 30 s ────► NORMAL
   │                            │
   │ panic button,              │ USB power after
   │ strong start-up anomaly    │ a removed SIM
   ▼                            ▼
HOSTILE ◄───────────────────────┘
   │
   ├── right phrase, or 72 h ──► NORMAL
   └── third wrong phrase ─────► LOCKDOWN (reset only with root)
```

`TRAVELER` is an optional state, set by hand from a terminal. `RECOVERY` is passed through briefly after a right phrase.

### 3.2 USB

From the most to the least effective on Android 10 and later:

1. `svc usb setFunctions none` asks Android itself for charging only.
2. ConfigFS: every gadget is detached from its controller, which cuts the data link. Its functions stay linked and Custos never attaches it again. That is left to Android, because attaching a gadget without functions crashed the kernel of a real phone.
3. `deny_new_usb`, on the few kernels that have it.
4. USB role and Type-C controls, the old `android_usb` interface, and system properties, as best effort.

On a stock kernel the USB service can attach the gadget again. A monitor looks every 2 seconds, and more often in panic mode, and detaches it. There can be short windows in between, and the kernel's own USB code stays reachable, so this does not stop exploits against it.

### 3.3 ADB

The monitor kills `adbd` when it appears, switches the setting off, resets the network ADB port, removes the sockets and deletes authorized keys. In panic mode the binaries are also covered with a bind mount.

### 3.4 Keys

On Android 10 and later, `vold` owns the encryption keys. A root shell cannot remove the key of the user who is unlocked. `keyctl` reaches only its own keyrings, and the old `vdc cryptfs` commands belong to full-disk encryption, which no longer exists. Custos can lock secondary users and work profiles, but **the only dependable eviction of the main key is a restart into BFU**. It is available as [restart on panic](../README.md#restart-on-panic), and off by default because it is more disruptive.

### 3.5 Sign-in data

Tokens on the phone can open cloud accounts. Panic mode deletes app files whose names suggest that they hold them. This works by name, so it misses some and deletes others that hold something else. It does not revoke anything on the server.

### 3.6 Start-up checks

An early script looks for recovery or EDL mode, a failed verified boot, known tool files and a changed boot image. These catch careless tampering, not a skilled attacker. A changed boot image is only an alert, because updates cause it too.

### 3.7 SELinux

Custos installs no SELinux rules. The engine runs in Magisk's own root domain.

### 3.8 The phrase

Stored as an unsalted SHA-512 hash that only root can read. Someone with root can try guesses against it quickly, or reset Custos without it. It protects panic mode from people without root access, and does not protect the data. The app sends the phrase to the engine through standard input, because Magisk records the arguments of `su -c`.

## 4. Choices between safety and convenience

- **A removed SIM is an alert, not panic.** Dual SIM, eSIM and travel cause it in daily life.
- **Two minutes after each unlock** before the screen locks again, so that the phrase can be typed.
- **A 72-hour timer.** A forgotten phrase should not cost the phone. The price is that panic mode does not last for ever.
- **Three attempts.** Guessing is cut short. The price is that mistakes are final.

## 5. Law and ethics

Custos is for people protecting their own device. Two points deserve attention:

- **Panic mode deletes files.** They are sign-in data, not documents, but in some places deleting anything during a search or seizure can be an offence.
- **It can be seen.** Someone can tell that the phone was closed down on purpose.

Users must find out which rules apply to them.

## 6. Evidence

| Claim | Basis |
|-------|-------|
| Engine and app work together, including panic, recovery, restart and removal of the module | Automated tests with simulated Android commands (`app/test/engine/run.sh`) |
| Monitors, volume trigger, panic mode and recovery work on a real phone | One phone, Android 13, Magisk |
| Panic mode, restarts, recovery, and both safe modes on Android 13 to 17 | Automated tests in emulators with Magisk, on every change to the app or the engine (`app/test/emulator/`). An emulator has no real USB port, SIM or maker's changes. No real phone with Android 14 or later |
| KernelSU, APatch | Not tested |
| Resistance to commercial tools | Not tested. No access to them |

## 7. Corrections to version 1.0

| Version 1.0 said | What is true |
|------------------|--------------|
| Keys are evicted from memory in panic mode, and again every 30 to 60 seconds | The main key stays until a restart. Eviction runs once |
| No user data is ever deleted or modified | App files that look like sign-in data are deleted |
| The named tools fail in every mode | Never tested. Tools that use exploits are out of scope |
| USB and ADB work as usual in the normal state | They are blocked in every state |
| SELinux keeps protecting if the rest is bypassed | Not verified, and not installed by the app |
| Five wrong PINs start panic mode | Not reliable on current Android |
| Panic mode always ends after 72 hours | Each restart begins the count again, and it does not apply after the third wrong phrase |

## 8. References

- [File-based encryption](https://source.android.com/docs/security/features/encryption/file-based), Android Open Source Project
- [Verified Boot](https://source.android.com/docs/security/features/verifiedboot), Android Open Source Project
- [Linux USB gadget configured through ConfigFS](https://docs.kernel.org/usb/gadget_configfs.html), kernel documentation

This document is released under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
