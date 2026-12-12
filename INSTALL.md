# Setting up a new machine

From a blank laptop to a working machine, using this repo.

## 1. Install Aurora

- Download Aurora DX and install it from a USB stick.
- On the first boot, if Secure Boot is on, choose **Enroll MOK**, then **Continue**, then **Yes**.
- Enter the password `universalblue` (nothing shows while you type; the keyboard is US layout here), then **Reboot**.

## 2. Turn on disk encryption

- In the installer, tick **Encrypt my data** and set a strong passphrase.
- This can't be added later without wiping the machine. Secure workstation profiles will refuse to continue if the disk isn't encrypted.

## 3. Set up your user

- Create your user account with a password.
- Leave automatic login off.

## 4. Get this repo

Open Terminal and run:

```bash
git clone https://github.com/sacha-lewis/linux
cd linux
```

No SSH key is needed, since the repo is public.

## 5. Make your profile

```bash
cp profile.example profile
```

Open `profile` in a text editor. Each line is one script name. Remove the `#` in front of what this machine should get, and leave the `#` on what it shouldn't.

`profile` is your machine's own file and is not committed (it's in `.gitignore`).

## 6. Apply it

```bash
./apply.sh
```

This runs each script listed in your profile, in order.

## 7. Run it again

```bash
./apply.sh
```

The second run should change nothing and report everything as already installed. If it tries to install something again, that script needs fixing.

## 8. Reboot and check

- Reboot, since some things only take effect after a restart.
- Sign in to the services where your data lives (Bitwarden, GitHub, Google Drive, and so on).

## Anything you did by hand

Write it down here. Each manual step is a script still waiting to be written.

-