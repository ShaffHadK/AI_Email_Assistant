import asyncio
import base64
import json
import os
import pickle
import re
import time
from fastapi import FastAPI, WebSocket, WebSocketDisconnect
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from googleapiclient.discovery import build
from transformers import AutoTokenizer, AutoModelForSequenceClassification, pipeline
import requests
from email.mime.text import MIMEText

# --- Configuration & Setup ---
app = FastAPI()
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"], allow_credentials=True, allow_methods=["*"], allow_headers=["*"],
)

# --- Gmail Authentication ---
SCOPES = ['https://www.googleapis.com/auth/gmail.modify']
def gmail_authenticate():
    creds = None
    if os.path.exists('token.pkl'):
        with open('token.pkl', 'rb') as token:
            creds = pickle.load(token)
    if not creds or not creds.valid:
        if creds and creds.expired and creds.refresh_token:
            from google.auth.transport.requests import Request
            creds.refresh(Request())
        else:
            from google_auth_oauthlib.flow import InstalledAppFlow
            flow = InstalledAppFlow.from_client_secrets_file('credentials.json', SCOPES)
            creds = flow.run_local_server(port=0)
        with open('token.pkl', 'w') as token:
            pickle.dump(creds, token)
    return build('gmail', 'v1', credentials=creds)

# --- Models & Pipelines ---
# Classifier from Hugging Face Hub
# The pipeline will automatically download the model if it's not found locally.
print("Loading models...")
CLASSIFIER_ID = "Shaffhad/distilbert-email-classifier" 
classifier = pipeline(
    "text-classification",
    model=CLASSIFIER_ID,       
    tokenizer=CLASSIFIER_ID,   
    device=0,
    truncation=True,
    max_length=512
)
gmail_service = gmail_authenticate()
print("✅ Models and Gmail service loaded successfully.")

# --- Helper Functions ---
def clean_email_text(text):
    text = re.sub(r'---------- Forwarded message ---------.*?\n', '', text, flags=re.DOTALL)
    text = re.sub(r'http\S+|www\S+', '', text)
    text = re.sub(r'\[image:.*?\]', '', text)
    text = re.sub(r'[^\w\s.,!?-]', '', text)
    text = re.sub(r'\s+', ' ', text).strip()
    return text

def ollama_inference(model_name, prompt):
    try:
        response = requests.post("http://localhost:11434/api/generate", data=json.dumps({"model": model_name, "prompt": prompt, "stream": False}))
        response.raise_for_status()
        return response.json()['response']
    except requests.exceptions.RequestException:
        return None

def mark_as_read(msg_id):
    try:
        gmail_service.users().messages().modify(userId='me', id=msg_id, body={'removeLabelIds': ['UNREAD']}).execute()
    except Exception as e:
        print(f"Error marking as read: {e}")

# --- WebSocket Manager ---
class ConnectionManager:
    def __init__(self):
        self.active_connections: list[WebSocket] = []
    async def connect(self, websocket: WebSocket):
        await websocket.accept()
        self.active_connections.append(websocket)
    def disconnect(self, websocket: WebSocket):
        self.active_connections.remove(websocket)
    async def broadcast(self, message: str):
        for connection in self.active_connections:
            await connection.send_text(message)

manager = ConnectionManager()

# --- Background Polling Task ---
async def email_polling_task():
    while True:
        print(f"({time.strftime('%H:%M:%S')}) Checking for new mail...")
        results = gmail_service.users().messages().list(userId="me", q="is:unread").execute()
        messages = results.get("messages", [])
        if messages:
            for message_info in messages:
                msg = gmail_service.users().messages().get(userId="me", id=message_info['id']).execute()
                subject = next((h['value'] for h in msg["payload"]["headers"] if h['name'].lower() == "subject"), "")
                body = ""
                if "parts" in msg["payload"]:
                    for part in msg["payload"]["parts"]:
                        if part["mimeType"] == "text/plain":
                            body = base64.urlsafe_b64decode(part["body"].get("data", "")).decode("utf-8")
                            break
                cleaned_text = clean_email_text(f"Subject: {subject}\n\n{body}")
                label = classifier(cleaned_text)[0]["label"]
                if label.lower() == "business":
                    print(f"Found business email: {subject}")
                    summary = ollama_inference("mistral", f"Concisely summarize this email:\n\n{cleaned_text}")
                    if summary:
                        await manager.broadcast(json.dumps({"id": msg['id'], "subject": subject, "summary": summary}))
                mark_as_read(msg['id'])
        await asyncio.sleep(10)

@app.on_event("startup")
async def startup_event():
    asyncio.create_task(email_polling_task())

# --- API Endpoints ---
@app.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    await manager.connect(websocket)
    try:
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        manager.disconnect(websocket)

class PreviewRequest(BaseModel):
    summary: str
    user_intent: str

# ### NEW ENDPOINT FOR PREVIEW ###
@app.post("/generate-reply")
async def generate_reply(request: PreviewRequest):
    try:
        prompt = f"""
        Original Email Summary: {request.summary}
        My Intent: {request.user_intent}
        Based on the summary and my intent, draft a professional and concise email reply.
        Do not include a subject line or any greetings like "Hi [Name],". Just write the body of the reply.
        """
        generated_reply = ollama_inference("mistral", prompt)
        if generated_reply:
            return {"status": "success", "generated_text": generated_reply.strip()}
        return {"status": "error", "detail": "Failed to generate reply from LLM."}
    except Exception as e:
        return {"status": "error", "detail": str(e)}

class Reply(BaseModel):
    message_id: str
    reply_text: str

@app.post("/send-reply")
async def send_reply(reply: Reply):
    try:
        original_message = gmail_service.users().messages().get(userId='me', id=reply.message_id).execute()
        headers = original_message['payload']['headers']
        msg_id_header = next((h['value'] for h in headers if h['name'].lower() == 'message-id'), None)
        subject = next((h['value'] for h in headers if h['name'].lower() == 'subject'), "Re: No Subject")
        to_header = next((h['value'] for h in headers if h['name'].lower() == 'from'), None)
        
        message = MIMEText(reply.reply_text)
        message['to'] = to_header
        message['subject'] = subject if subject.startswith("Re:") else f"Re: {subject}"
        if msg_id_header:
            message['In-Reply-To'] = msg_id_header
            message['References'] = msg_id_header
        
        create_message = {'raw': base64.urlsafe_b64encode(message.as_bytes()).decode(), 'threadId': original_message['threadId']}
        sent_message = gmail_service.users().messages().send(userId="me", body=create_message).execute()
        return {"status": "success", "message_id": sent_message['id']}
    except Exception as e:
        return {"status": "error", "detail": str(e)}
