# DutyLog 📅

Welcome to **DutyLog** – a simple and intuitive app designed to help users easily manage and view duty schedules. Initially created as a heartfelt gesture for my in-laws to  easily view their daughter's duty schedule, the app is now multi-user friendly, making it perfect for anyone needing to organize and track schedules effortlessly.

<img src="assets/images/splash_screen.png" alt="Home Screen" width="300"/>

## 🎯 Project Overview

Sign in with Google to create duty rosters and edit them, then share a view-only link with family or friends. They can open the link in the app without an account, and you can stop sharing at any time.

The app talks to a small Cloudflare Worker that stores duties in a D1 database. No secrets are shipped in the app.

## 🛠️ Getting Started

1. Deploy the backend and create the Google sign-in client IDs by following [worker/README.md](worker/README.md).
2. Put the Worker URL and web client ID in `lib/config.dart`.
3. Run the app:

```bash
flutter run
```

## 🚀 Usage

1. Open the **Duty rosters** page and sign in with Google.
2. Create a roster, then tap a day in its calendar to set the duty and a comment.
3. Tap the share icon next to a roster to send a view-only link, or **Stop sharing** to disable every link to it.

## 📸 Screenshots

Here's a sneak peek of what DutyLog looks like:

<div style="display: flex; gap: 10px;">
   <img src="assets/images/screenshots/day_duty.png" alt="Home Screen if Day Duty" width="200"/>
   <img src="assets/images/screenshots/night_duty.png" alt="Home Screen if Night Duty" width="200"/>
   <img src="assets/images/screenshots/off_duty.png" alt="Home Screen if Off Duty" width="200"/>
   <img src="assets/images/screenshots/duty_calendar.png" alt="Duty Calendar page" width="200"/>
   <img src="assets/images/screenshots/edit_duty.png" alt="Duty edit page" width="200"/>
   <img src="assets/images/screenshots/add_user.png" alt="Add user page" width="200"/>
</div>

## 🤝 Contributing

Want to make DutyLog even better? You're welcome to contribute!

- Fork the repo.
- Create a new branch (git checkout -b feature/amazing-feature).
- Commit your changes (git commit -m 'Add some amazing feature').
- Push to the branch (git push origin feature/amazing-feature).
- Open a Pull Request.

## 📄 License

This project is licensed under the MIT License.

## ❤️ A Special Note

DutyLog started as a project to simplify my wife's duty schedule tracking for my in-laws and has now grown into a versatile tool for anyone who needs organized scheduling. Whether for personal or professional use, it’s built with love to make life a little easier for everyone!