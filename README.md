# 🤖 AI Email Assistant

### A smart agent to classify, summarize, and draft email replies using a self-hosted LLM and a Flutter app.

This project is a complete, end-to-end system that filters promotional clutter, summarizes important emails, and helps you draft professional replies in seconds—transforming your inbox into a focused workspace.

---

### 🚀 Features

* **Real-Time Triage:** A FastAPI backend polls your Gmail account, preprocesses emails, and uses a custom-trained DistilBERT model to classify them.
* **Private AI Summarization:** Business-critical emails are summarized by a powerful Mistral LLM running on a private server via Ollama.
* **Interactive Mobile Dashboard:** A clean, responsive Flutter app receives summaries in real-time via WebSockets.
* **AI-Powered Reply Drafting:** Users can type a short intent, and the LLM will generate a full, professional reply for preview before sending.

---

### 🛠️ Tech Stack

* **Backend:** Python, FastAPI, WebSockets
* **AI / ML:** Hugging Face `transformers`, Custom-Trained DistilBERT, Ollama, Mistral 7B
* **Frontend:** Flutter, Dart
* **APIs & Infra:** Gmail API, OAuth 2.0

---

### 🔧 Setup & Installation Guide

This guide will walk you through setting up the project on your own machine.

**Prerequisites:**
* Python 3.10+
* Flutter SDK
* Ollama installed and running with the Mistral model (`ollama pull mistral`)

#### **Step 1: Get Your Google API Credentials (Crucial for Privacy)**

This project requires you to use your own Google API credentials. Your private keys will **never** be committed to this repository.

1.  **Enable the Gmail API:** Go to the [Google Cloud Console](https://console.cloud.google.com/apis/library/gmail.googleapis.com) and enable the Gmail API for a new project.
2.  **Configure the OAuth Consent Screen:**
    * Go to the [OAuth Consent Screen](https://console.cloud.google.com/apis/credentials/consent).
    * Choose **"External"** for the user type and add your email as a **Test User**.
3.  **Create OAuth 2.0 Credentials:**
    * Go to [Credentials](https://console.cloud.google.com/apis/credentials).
    * Click **"Create Credentials"** -> **"OAuth client ID."**
    * Select **"Desktop app"** as the application type.
4.  **Download Your Credentials:**
    * Rename the downloaded JSON file to **`credentials.json`** and place it inside the **`backend/`** folder.

#### **Step 2: Set Up the Backend**

```bash 
# Clone the repository
git clone [https://github.com/your-username/ai-email-assistant.git](https://github.com/your-username/ai-email-assistant.git)
cd ai-email-assistant

# Navigate to the backend directory
cd backend

# Create and activate a virtual environment
python3 -m venv venv
source venv/bin/activate

# Install dependencies
pip install -r requirements.txt

# Run the backend server
# The first time you run this, it will open a browser for you to authenticate with Google.
# This will create a `token.pkl` file inside the `backend/` folder.
uvicorn main:app --reload --host 0.0.0.0

#### **Step 3: Set up the frontend**

# Open a NEW terminal and navigate to the root project folder
cd ai-email-assistant

# Navigate to your Flutter project directory
cd frontend/mail_assistant/ui

# Clean the project to ensure no old build artifacts exist
flutter clean

# Get dependencies
flutter pub get

# IMPORTANT: Configure the Backend URL
# Open `lib/main.dart` and update the `BACKEND_URL` constant with the IP address
# of the machine running the backend server. (Use `hostname -I` in WSL to find the IP).

# Run the app
flutter run

#### **Step 4: AI Model**

The custom-trained DistilBERT classification model is hosted on the Hugging Face Hub. **No manual download is necessary.**

When you run the backend server for the first time, the script will automatically download and cache the model from the Hub.