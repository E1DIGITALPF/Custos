# Scenarios

What Custos can do in four situations, and what you have to do yourself. Read [what it cannot do](../README.md#what-it-cannot-do) first.

This is not legal advice. Whether you can be made to unlock a phone, and whether deleting data is punished, depends on the country and on the case. Panic mode deletes sign-in files. Ask a lawyer before you travel. The [EFF](https://www.eff.org/issues/border-searches) publishes material about searches at the US border.

## Before any of them

- Use a long PIN or a password.
- Make a backup that does not travel with you.
- Know your recovery phrase by heart, and keep a written copy somewhere safe, away from the phone.
- Run **Test panic mode** at home, and the [self-audit](SELF_AUDIT.md).

## Theft

**What helps.** The lock screen and Android's encryption do most of the work. USB data and ADB are blocked, so plugging the phone into a computer shows nothing. If the thief takes the SIM out and connects a cable or a charger within about 30 seconds, panic mode starts.

**What does not.** Do not count on the wrong-PIN trigger. It is not reliable. In panic mode the phone is in airplane mode, so you cannot find it over the network.

**Afterwards.** Close your sessions from another device, block the SIM and change important passwords.

## Border or checkpoint

**Before you arrive.** Turn the phone off. Until you enter the PIN after switching it on, most of your data is encrypted and its key is not in memory. Nothing that Custos does while the phone is on is as strong.

**If it is on and about to be taken.** Press volume down 5 times. If you have set up [restart on panic](../README.md#restart-on-panic), the phone also returns to the state above.

**Think about this.** Panic mode is easy to notice: a locked phone in airplane mode. Custos and Magisk are visible to anyone who gets past the lock (see [the Magisk app](#the-magisk-app)). There is no decoy profile. If you unlock the phone for them, Custos does not protect you.

**Afterwards.** If the phone was out of your sight, treat it with suspicion. Custos looks for some signs of tampering at start-up, and will miss many others.

### The Magisk app

The Magisk app is easier to recognise than Custos. Since version 31.1 it can no longer hide under another name, and [its author suggests](https://github.com/topjohnwu/Magisk/releases/tag/v31.1) uninstalling it once every app has its permission. Root and the permissions stay, because they are not kept in the app. This has not been tested with Custos, so try it at home:

1. Check that Custos says **Protected**.
2. Uninstall the Magisk app. Never use its own **Uninstall** option, which removes root.
3. Restart and check that Custos still says **Protected**.

Without that app you cannot give root to other apps or update Magisk. Install the same version again when you need it. Versions before 31.1 may put the app back by themselves.

This only helps against a quick look. The name Custos stays visible, and a person who searches the phone with the right tools will still find root.

## Seizure for hours or days

**What helps.** Panic mode survives restarts. A phone that was turned off, or that restarted on panic, holds no key in memory.

**What does not.** If the phone was on and had been unlocked once, the key is still in memory, and tools that exploit the system may reach the data without USB debugging. Custos cannot prevent that.

**The 72-hour timer.** Panic mode ends by itself after 72 hours with the phone on, counted again from each restart. The lock screen and the USB and ADB blocking stay. The radios come back, which can matter: a connected phone can receive remote commands and sync. To change it, edit `failsafe_hours` in `/data/adb/custos/triggers.conf`. With 0 it never ends, so a forgotten phrase means resetting Custos from a root terminal.

## A laboratory

Out of scope. With time and resources, chip-off, JTAG, ISP and unpublished exploits are possible, and Custos does not stop them. What is left is Android's encryption and the strength of your PIN.

## Quick reference

| Situation | Do this |
|-----------|---------|
| Approaching a checkpoint | Turn the phone off |
| Phone on and about to be taken | Volume down 5 times |
| Phone back in your hands | PIN, open Custos, recovery phrase |
| Phrase forgotten | Stop trying. Leave it on, charging, for 72 hours |
| Third wrong phrase | [Reset from a root terminal](HOSTILE_CUSTODY_PROFILE.md#leaving) |
