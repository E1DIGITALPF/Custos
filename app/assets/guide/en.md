# What Custos does
> The idea in one minute

Custos makes it harder to copy the data on your phone through the USB port, and gives you a panic mode for when someone is about to take the phone from you.

While Custos is on, it does two things all the time:

- It blocks data over USB. The phone only charges.
- It blocks ADB, the Android debugging channel that phone-extraction tools often use.

When you start panic mode, it also locks the screen, turns off the radios, turns the fingerprint off and signs you out of apps. Only your recovery phrase brings the phone back to normal.

Custos needs a phone with root. It works by itself: you do not need to install the old Magisk module.

**Good to know:** Custos is a prototype. It has been tested on one real phone, with Android 13 and Magisk, and in simulated phones with Android 13 to 17. Other phones and versions may behave differently, so test yours before you rely on it.

# Getting started
> Turn Custos on for the first time

1. Open Custos. The first time, it shows a short tutorial that you can skip. Then give it root: open Magisk, go to Superuser, tap **+** and turn Custos on. Versions of Magisk before 31.1 ask you instead: allow it, with no time limit.
2. Choose a recovery phrase and type it twice. It needs at least 8 characters. Longer is better.
3. Tap **Turn on Custos**.
4. Restart the phone and open Custos again. The screen should say **Protected**, with the three monitors **Active**.
5. Try it at home before you need it: open the ⋮ menu and choose **Test panic mode**.

Before the test, back up anything you cannot lose. Panic mode deletes sign-in files from your apps. The topic **Panic mode** explains it.

From then on Custos starts with the phone. You do not need to keep the app open.

# The main screen
> What each word and colour means

- **Protected**: everything is running.
- **Alert**: something unusual happened, such as the SIM being removed. It returns to normal by itself after about 30 seconds.
- **Not fully protected**: at least one monitor is stopped. Restart the phone and check again.
- **Panic mode is on**: the phone is closed down until you enter your phrase.
- **Permanently locked**: there were too many wrong phrases. See **Leaving panic mode**.
- **Not protected yet**: Custos is installed but not turned on.

## The rows below

- **Panic buttons**: watches the volume and power buttons.
- **USB blocking**: keeps the USB port on charging only.
- **ADB blocking**: closes Android debugging whenever it opens.
- **Recovery phrase**: says **Yours** once you have chosen one.
- **Engine**: the part of Custos that does the work, and its version. **This app** is the normal value. **Magisk module** means the old module is doing the work.

# Panic mode
> How to start it and what it does

There are two ways to start it yourself:

- Press volume down 5 times within 3 seconds. The app does not need to be open.
- Hold the red button in the app for a little over a second. A short tap does nothing.

The phone vibrates three times when it is done.

## What it does

- Locks the screen.
- Blocks USB data and ADB, and keeps checking every second.
- Turns airplane mode on, and turns it on again if someone turns it off. It is not instant: on one phone it took between 4 and 25 seconds.
- Blocks Android's safe mode, and tells Android itself to refuse USB file transfer and debugging.
- Stops apps from being uninstalled, so nobody can take away the screen where you enter your phrase. This covers all your apps, not only Custos, until panic mode ends.
- Turns off the fingerprint setting. Your PIN, pattern or password still unlocks the phone.
- Signs you out of apps, clears the clipboard, the notifications and the words your keyboard has learned.

Panic mode survives a restart. Turning the phone off and on does not end it. With **Restart on panic** switched on in **Settings**, the phone also restarts as soon as panic mode starts.

## What you can lose

To sign you out, Custos deletes files inside your apps whose names look like sign-in data, for example with "token", "session" or "auth" in them. It does not touch your photos, videos or documents. But an app can lose its settings, or data that it kept in one of those files, and it may not sign you out of every app. Keep a backup of what matters.

## Avoid accidents

Turning the volume down fast with the button can start panic mode. If that happens, enter your phrase in the app.

# Leaving panic mode
> With your phrase, or by waiting

1. Unlock the phone with your PIN, pattern or password.
2. Open Custos.
3. Type your recovery phrase and tap **Leave panic mode**.

After each unlock you have about 2 minutes before the screen locks again. If you run out of time, unlock it and carry on.

## You have three attempts

The third wrong phrase is final. Custos erases the phrase and the app can no longer leave panic mode. The app shows how many attempts are left. If you are not sure, stop and wait.

## If you forgot the phrase

Panic mode ends by itself after 72 hours, with the phone turned on. **Every restart begins the 72 hours again**, so leave the phone charging and do not restart it.

This only works while you still have attempts left. After the third wrong phrase there is no automatic exit.

## If it says "Permanently locked"

Your files are still there. You need a terminal app with root, such as Termux:

1. Restart the phone and unlock it with your PIN.
2. Run this command in the terminal:

    su -c 'rm -rf /data/adb/custos/state.db /data/adb/custos/.panic /data/adb/custos/.recovery_failures /data/adb/custos/.recovery_lockout'

3. Restart the phone, open Custos and choose a new phrase.
4. Turn airplane mode off, and turn the fingerprint on again in the Android settings.

# The recovery phrase
> How to choose it and look after it

It is not your PIN. The PIN unlocks the screen. The phrase takes Custos out of panic mode.

- Choose several words that you can remember under stress.
- Do not reuse your PIN or another password.
- Capital letters, spaces and accents count.
- The \ character is not allowed.
- Do not keep it on this phone. A written copy in a safe place, away from the phone, can save you.

Custos does not store the phrase itself, only a fingerprint of it (a SHA-512 hash). Nobody can recover it for you. Someone with root on your phone could copy that hash and try to guess the phrase, so a short phrase is a weak one.

To change it, tap **Change phrase** on the main screen. You cannot change it during panic mode.

# The PIN of the app
> So that nobody touches your settings

It is optional and off by default. Switch on **PIN to open Custos** in **Settings**. It needs at least 4 digits. To change it, switch it off and on again.

Custos asks for it when you open the app and every time you come back to it. It stops someone who picks up your unlocked phone and wants to change the settings or remove the engine.

- **It is not in the way in an emergency.** The red button and the volume shortcut work without the PIN. Leaving panic mode only takes your phrase.
- **Use a different PIN from the one of your screen.** If someone finds it out, it should not unlock the phone.
- **Mistakes never lock or erase anything.** After the third one you wait 30 seconds, and then longer each time, up to 15 minutes.

## If you forget it

Tap **I forgot the PIN** and enter your recovery phrase. Mistakes here do not count towards the permanent lock. You can then choose another PIN in **Settings**.

## What it does not do

It does not hide that Custos is installed. It does not stop someone who knows how to use root either, because they can undo Custos without opening the app.

# What sets Custos off
> Buttons, SIM, USB and startup

## Starts panic mode

- Volume down 5 times within 3 seconds, unless you switched it off in **Settings**.
- The red button in the app.
- The SIM is removed and the phone is getting power from a USB cable, or gets it while the alert lasts.
- The phone starts in a way that points to tampering: recovery or EDL mode, a failed verified boot, or files that extraction tools leave behind.

## Starts an alert

- The SIM is removed, unless you switched it off in **Settings**.
- The power button is pressed 7 times within 5 seconds. On many phones, pressing it 5 times calls emergency services.
- Airplane mode is switched 3 times within 5 seconds.
- Something small changed at startup, for example after a system update.

An alert only makes the phone vibrate and watch more closely. It ends after about 30 seconds.

## Do not count on these

- **Wrong PINs.** There is a check for 5 wrong attempts, but it depends on a message that many phones do not write, and it can miss it. Do not rely on it.
- **A cable with the screen off.** Nothing happens. USB data is blocked anyway.

# USB and debugging
> Why your computer no longer sees the phone

While Custos is on, USB is for charging only, all the time and not just in panic mode. That means:

- No copying files to a computer by cable.
- No USB tethering, no Android Auto by cable, and no ADB.
- On some phones, USB headphones, keyboards and drives may also stop working.
- Custos turns off the developer options, and forgets the computers you had authorized for debugging.

To copy files, use Wi-Fi or a memory card. If you need the cable, choose **Remove the engine** in the ⋮ menu, restart, and turn Custos on again afterwards. You will not be protected in between.

On most phones, Android itself can try to open the port again for a moment. Custos checks every couple of seconds and closes it. Leaving panic mode does not open it either.

# Before a checkpoint
> Borders, police checks and other risky moments

1. **Turn the phone off before you arrive.** This is the strongest step. Until you enter your PIN after switching it on, most of your data stays encrypted and the key is not in memory.
2. Use a long PIN or a password, not a pattern.
3. Carry less. What is not on the phone cannot be taken from it.
4. Make a backup and leave it at home.
5. Check that Custos says **Protected** the day before.
6. Know your phrase by heart, and know your rights in that country.

If the phone is on and they are about to take it, press volume down 5 times.

## Think about this first

- Panic mode is visible. Whoever holds the phone sees a locked phone in airplane mode, and the Custos and Magisk icons if they get past the lock. With Magisk 31.1 or later you can uninstall the Magisk app once Custos has root, and root stays. We have not tested this with Custos: do it at home, restart and check that it says **Protected**. Never use the uninstall option inside Magisk, which removes root.
- Custos has no fake profile and no decoy PIN. It does not hide that you use it.
- In some countries, refusing to unlock a phone or deleting data can have legal consequences. Panic mode deletes sign-in files. Custos cannot tell you what is legal where you are. Ask a lawyer.

# What Custos cannot do
> Limits you should know

- **It cannot help if you unlock the phone for them.** With the phone open, everything you see can be seen or copied by hand.
- **It cannot stop someone who has your PIN.** They can unlock the phone, use root and undo Custos.
- **It does not remove the encryption key from memory.** While the phone is on and has been unlocked once, the key stays there. Only turning it off or restarting removes it.
- **It cannot stop attacks on the hardware**, or unknown flaws in Android or in the chip.
- **It cannot block Magisk's safe mode.** Panic mode blocks the one of Android. But holding volume down early while the phone starts makes Magisk skip Custos, and so can two failed starts in a row. They still need your PIN, but Custos no longer watches USB during that start. Panic mode comes back with the next normal start, and the app tells you that the phone started without Custos.
- **It does not make root safe.** A rooted phone with an unlocked bootloader is easier to attack than an untouched one.
- **It does not protect what is in the cloud.** Signing out of an app on the phone does not close your account elsewhere.
- **It is not proven against any forensic product.** It closes the ways in that they commonly use, but nobody has tested Custos against them.

# The ⋮ menu
> What each option does

- **Repeat the tutorial**: shows the first-run tutorial again. It has a rehearsal that does not touch your phone.
- **Settings**: switches for **Volume down 5 times**, **SIM removed**, **Restart on panic** and **PIN to open Custos**. It appears when the app engine is on and up to date.
- **Look for a new version**: opens the download page in your browser. The visit stays in the browser history.
- **Copy diagnostics**: copies a technical report that you can paste when you ask for help. It does not include your phrase. It does include your Android version and recent Custos activity, so read it before you share it.
- **Test panic mode**: the real panic mode. If you cannot leave with your phrase, it ends by itself after 5 minutes. It never restarts the phone. Do not restart it yourself during the test, because then panic mode stays on.
- **Use the app engine**: appears if the old Magisk module is doing the work. It hands the work over to the app.
- **Delete the Magisk module**: appears once the app is doing the work. The old module is no longer needed.
- **Go back to the module**: undoes the change, if the module is still there.
- **Remove the engine**: turns Custos off.

During panic mode the menu only offers **Copy diagnostics**.

# Updating
> New versions of the app

1. Open the ⋮ menu, choose **Look for a new version** and download the new APK. It is the Releases page of E1DIGITALPF/Custos on GitHub.
2. Install it over the old one. Your phrase and settings stay.
3. Open Custos. If it says **This app brings a different engine version**, tap **Update engine**.
4. Restart the phone.

The app has no internet permission, so it cannot tell you when there is a new version.

If Android refuses to install it, the APK is signed with another key. Do not uninstall the old one before you have used **Remove the engine**.

# Removing Custos
> In this order

1. Open the ⋮ menu and choose **Remove the engine**.
2. Restart the phone.
3. Uninstall the app.

Android refuses to uninstall apps during panic mode, so leave it first.

If you only uninstall the app, Custos keeps running and you no longer have a screen to control it. If that happens, install the app again and start at step 1.

The PIN of the app is erased when you remove the engine. Your phrase, settings and activity records stay in a private folder. To delete them too, run this in a terminal with root:

    su -c 'rm -rf /data/adb/custos'

# When something fails
> Common problems and what to try

## "Custos needs root"

Open Magisk, go to Superuser and turn Custos on. If it is not in the list, tap **+** to find it. Then tap **Try again**.

## "Not fully protected"

Restart the phone and wait a minute. If a monitor is still stopped, use **Copy diagnostics** to ask for help.

## The volume buttons do nothing

Check that **Panic buttons** says **Active**. Press all five within 3 seconds, without holding. Some phones may name their buttons differently. In that case use the red button in the app.

## It keeps going into alert

It is normal for about 30 seconds after a system update or a SIM change. If it happens every day, copy the diagnostics.

## The network does not come back after panic mode

If airplane mode was already on before the panic, Custos leaves it on. Switch airplane mode on and off. If that is not enough, restart the phone.

## The fingerprint does not work after panic mode

Unlock once with your PIN. If it still does not work, check the fingerprint in the Android settings.

## The computer does not see the phone

That is what Custos does. See **USB and debugging**.

## The phone does not start properly

When the logo of the brand appears, hold volume down until Android has started. That is Magisk's safe mode, and Custos does not start there. It also switches off your Magisk modules, so turn them on again in Magisk. Then restart normally. If the problem comes back, delete the engine from a terminal with root and restart:

    su -c 'for r in no_safe_boot no_debugging_features no_usb_file_transfer no_uninstall_apps; do pm set-user-restriction $r 0; done; rm -rf /data/adb/custos-app'

# Advanced settings
> For people who use a terminal

Most people only need **Settings** in the ⋮ menu. The rest needs a terminal with root.

## Restart when panic starts

Switch on **Restart on panic** in **Settings**. This takes the encryption key out of memory, which nothing else in panic mode does. The phone restarts at once, so signing out of apps may not finish. Afterwards you need your PIN, and then your phrase.

## Triggers

They are in this file, and changes apply at once:

    /data/adb/custos/triggers.conf

- `volume_down:5:3:enabled` means 5 presses within 3 seconds. To make accidents less likely, raise the first number.
- `sim_removed:alert` can be `enabled` (panic at once) or `disabled`.
- `alert_timeout:30` is how long an alert lasts, in seconds.
- `failsafe_hours:72` is when panic mode ends by itself. With 0 it never does.

Writing `disabled` in the last field switches off `volume_down`, `power_button` or `airplane_toggle`. **Careful:** without the volume shortcut, the red button in the app is the only way to start panic mode yourself.

# Your privacy
> What Custos stores and what it sends

Custos sends nothing. The app does not have the internet permission, there are no accounts, no ads and no statistics. This guide is inside the app and works without a connection.

On the phone, in a folder that only root can read, it stores:

- The hash of your phrase, not the phrase.
- The current state and your settings.
- The hash of the app's PIN, if you use one. It is in another folder, encrypted until you first unlock the phone.
- Records with the date of each panic, each attempt to leave it and each startup problem.

Those records can show that you used panic mode. If you prefer, delete them:

    su -c 'rm -f /data/adb/custos/*.log'

Screenshots are blocked while a phrase or PIN box is on the screen. Android does not include Custos in its backups.

# How it works inside
> For the curious

The app contains the engine: a set of shell scripts, the same ones the old Magisk module used. When you turn Custos on, the app copies them to `/data/adb/custos-app` and leaves two small files in Magisk's startup folders, `post-fs-data.d` and `service.d`. That is why it starts with the phone without a module.

- An early check looks for signs of tampering before Android finishes starting.
- One monitor looks after USB, another after ADB, and another after the buttons.
- A watchdog checks every 30 seconds and starts a monitor again if it stops.
- A timer ends panic mode after 72 hours.

The app only talks to the engine. If you close it, or if Android closes it, the protection stays.

It is free software. The code and the technical documentation are on GitHub, in E1DIGITALPF/Custos.
