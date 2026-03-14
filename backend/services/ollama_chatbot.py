import requests
import json
import uuid

OLLAMA_URL = "http://localhost:11434"
CHAT_MODEL = "llama3.2"

# Store active sessions
_sessions = {}

class FarmAdvisor:
    def __init__(self, farmer_name: str, crop: str,
                 health_score: float, disease: str,
                 nitrogen: str, phosphorus: str, potassium: str,
                 predicted_yield: float, loss_pct: float,
                 weather_city: str, temp_c: float,
                 actions: list, language: str = "hindi"):
        self.session_id = str(uuid.uuid4())
        self.language   = language
        self.history    = []  # conversation history
        
        # Build system prompt with all farm context
        lang_instruction = {
            "hindi":   "HAMESHA Hindi mein jawab do. English bilkul mat bolna.",
            "marathi": "HAMESHA Marathi mein jawab do. English bilkul mat bolna.",
            "english": "Always respond in English only.",
        }.get(language, "HAMESHA Hindi mein jawab do.")
        
        actions_text = "\n".join(
            [f"  {i+1}. {a}" for i, a in enumerate(actions)]
        ) if actions else "  Koi pending action nahi"
        
        self.system_prompt = f"""Tu AgriScan AI ka expert farm advisor hai.
{lang_instruction}

FARMER KI JAANKARI:
Naam: {farmer_name}
Fasal: {crop}
Health Score: {health_score}%
Detected Bimari: {disease}
Nitrogen (N): {nitrogen}
Phosphorus (P): {phosphorus}
Potassium (K): {potassium}
Predicted Yield: {predicted_yield} Tons/Ha
Potential Loss: {loss_pct}%
Mausam: {temp_c}°C, {weather_city}

PENDING KAAM:
{actions_text}

RULES:
{lang_instruction}
Simple bhasha use kar - koi technical jargon nahi
Short jawab de - max 4-5 lines
Practical aur budget-friendly advice de
Friendly aur encouraging tone rakho
Agar kuch nahi pata toh honestly bol
Hamesha farmer ke fayde ke baare mein socho"""

    def chat(self, user_message: str) -> str:
        """
        Send message, get response from Ollama.
        Maintains conversation history.
        """
        # Add to history
        self.history.append({
            "role": "user",
            "content": user_message
        })
        
        # Build messages for Ollama
        messages = [{"role": "system", "content": self.system_prompt}]
        messages.extend(self.history)
        
        try:
            payload = {
                "model": CHAT_MODEL,
                "messages": messages,
                "stream": False,
                "options": {
                    "temperature": 0.7,
                    "top_p": 0.9,
                    "num_predict": 300,  # max tokens
                }
            }
            
            resp = requests.post(
                f"{OLLAMA_URL}/api/chat",
                json=payload,
                timeout=180
            )
            
            if resp.status_code == 200:
                response_text = resp.json()['message']['content']
                # Add AI response to history
                self.history.append({
                    "role": "assistant",
                    "content": response_text
                })
                return response_text
            else:
                return self._fallback_response(user_message)
                
        except requests.Timeout:
            return self._fallback_response(user_message)
        except Exception as e:
            print(f"[CHAT] Error: {e}")
            return self._fallback_response(user_message)

    def stream_chat(self, user_message: str):
        """
        Streaming version — yields tokens one by one.
        Flutter SSE endpoint ke liye.
        """
        self.history.append({
            "role": "user",
            "content": user_message
        })
        
        messages = [{"role": "system", "content": self.system_prompt}]
        messages.extend(self.history)
        
        try:
            payload = {
                "model": CHAT_MODEL,
                "messages": messages,
                "stream": True,
                "options": {"temperature": 0.7, "num_predict": 300}
            }
            
            full_response = ""
            
            with requests.post(
                f"{OLLAMA_URL}/api/chat",
                json=payload,
                stream=True,
                timeout=300
            ) as resp:
                for line in resp.iter_lines():
                    if line:
                        try:
                            data = json.loads(line)
                            token = data.get('message', {}).get('content', '')
                            if token:
                                full_response += token
                                yield token
                            if data.get('done'):
                                break
                        except:
                            continue
            
            # Save full response to history
            self.history.append({
                "role": "assistant",
                "content": full_response
            })
            
        except Exception as e:
            print(f"[CHAT] Stream error: {e}")
            fallback = self._fallback_response(user_message)
            yield fallback

    def get_greeting(self) -> str:
        """Language-specific greeting."""
        greetings = {
            "hindi": f"Namaste! Main aapka AgriScan Farm Advisor hoon. "
                     f"Aapki fasal ke baare mein koi bhi sawaal poochh sakte hain. 🌾",
            "marathi": f"Namaskar! Mi tumcha AgriScan Farm Advisor aahe. "
                       f"Tumchya pikaabaadal kahi vicharayche asale tar sangaa. 🌾",
            "english": f"Hello! I'm your AgriScan Farm Advisor. "
                       f"Ask me anything about your crop. 🌾",
        }
        return greetings.get(self.language, greetings["hindi"])

    def _fallback_response(self, message: str) -> str:
        """Rule-based fallback when Ollama fails."""
        msg_lower = message.lower()
        
        responses = {
            "hindi": {
                "nitrogen": "Urea (46% N) @ 15 kg/acre daalein. 3 din ke andar. Subah ya shaam daalein.",
                "bimari": "Mancozeb 75% WP @ 2g/litre spray karein. Dopahar ko mat karein.",
                "paani": "Subah 6-8 baje ke beech sinchai karein. Drip irrigation best hai.",
                "yield": "Health score badhane ke liye NPK balance karein aur disease control karein.",
                "default": "Main samajh nahi paya. Kripya dobara poochhein ya simple Hindi mein likhein."
            }
        }
        
        lang_resp = responses.get(self.language, responses["hindi"])
        
        for keyword, response in lang_resp.items():
            if keyword != "default" and keyword in msg_lower:
                return response
        return lang_resp["default"]


def create_session(farmer_name, crop, health_score, disease,
                   nitrogen, phosphorus, potassium,
                   predicted_yield, loss_pct,
                   weather_city, temp_c, actions,
                   language="hindi") -> dict:
    """Create new chat session. Called from Flask."""
    advisor = FarmAdvisor(
        farmer_name=farmer_name, crop=crop,
        health_score=health_score, disease=disease,
        nitrogen=nitrogen, phosphorus=phosphorus,
        potassium=potassium, predicted_yield=predicted_yield,
        loss_pct=loss_pct, weather_city=weather_city,
        temp_c=temp_c, actions=actions, language=language
    )
    _sessions[advisor.session_id] = advisor
    
    return {
        "session_id": advisor.session_id,
        "greeting":   advisor.get_greeting(),
        "success":    True
    }

def get_session(session_id: str) -> FarmAdvisor:
    """Get existing session by ID."""
    return _sessions.get(session_id)

def is_ollama_available() -> bool:
    """Check if Ollama is running."""
    try:
        resp = requests.get(f"{OLLAMA_URL}/api/tags", timeout=3)
        return resp.status_code == 200
    except:
        return False
