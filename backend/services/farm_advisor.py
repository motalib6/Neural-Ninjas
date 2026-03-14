"""
farm_advisor.py — AI-Powered Farm Chatbot
AgriScan AI | HYPERSPACE INNOVATION HACKATHON 2026
---------------------------------------------------
Multi-LLM Farm Advisory Engine with:
  1. Groq (Primary — blazing fast, llama-3.3-70b)
  2. Google Gemini (Fallback — gemini-1.5-flash)
  3. Rule-based fallback (if both APIs fail)

Supports Hindi/Marathi/English advisory with streaming.
"""

import uuid
import os
import logging
from typing import Generator

from dotenv import load_dotenv
load_dotenv()

logger = logging.getLogger("AgriScan.FarmAdvisor")

# ── LangChain imports with graceful fallback ──────────────────────────────────
try:
    from langchain.schema import HumanMessage, AIMessage, SystemMessage
except ImportError:
    # Minimal stubs if langchain is missing
    class HumanMessage:
        def __init__(self, content=""): self.content = content
    class AIMessage:
        def __init__(self, content=""): self.content = content
    class SystemMessage:
        def __init__(self, content=""): self.content = content

# Global dict to store active sessions
advisor_sessions = {}


def get_fallback_tips(disease, npk_status):
    """Fallback tips if LLM is unavailable"""
    tips = []

    # NPK checks
    n_status = npk_status.get("nitrogen", "")
    p_status = npk_status.get("phosphorus", "")
    k_status = npk_status.get("potassium", "")

    if isinstance(n_status, str) and n_status.lower() in ("low", "deficient"):
        tips.append("Urea 15kg/acre apply karein — nitrogen kami hai.")
    if isinstance(p_status, str) and p_status.lower() in ("low", "deficient"):
        tips.append("DAP fertilizer add karein root growth ke liye.")
    if isinstance(k_status, str) and k_status.lower() in ("low", "deficient"):
        tips.append("MOP (Muriate of Potash) 10kg/acre add karein.")

    # Disease checking
    if disease and disease.lower() not in ("healthy", "none", "unknown", ""):
        tips.append(f"'{disease}' detected — affected leaves turant remove karein aur fungicide spray karein.")

    tips.append("Sahi samay par sinchai (irrigation) karein — subah 6-8 baje.")

    return tips[:3]  # Return top 3 tips


def _create_groq_llm():
    """Try to create Groq LLM client"""
    groq_key = os.getenv("GROQ_API_KEY")
    if not groq_key:
        return None
    try:
        from langchain_groq import ChatGroq
        llm = ChatGroq(
            model="llama-3.3-70b-versatile",
            groq_api_key=groq_key,
            temperature=0.3,
            max_tokens=1024,
        )
        logger.info("✅ Groq LLM initialized (llama-3.3-70b-versatile)")
        return llm
    except Exception as e:
        logger.warning(f"⚠️  Groq init failed: {e}")
        return None


def _create_gemini_llm():
    """Try to create Google Gemini LLM client"""
    gemini_key = os.getenv("GEMINI_API_KEY")
    if not gemini_key:
        return None
    try:
        from langchain_google_genai import ChatGoogleGenerativeAI
        llm = ChatGoogleGenerativeAI(
            model="gemini-2.0-flash",
            google_api_key=gemini_key,
            temperature=0.3,
            max_tokens=1024,
        )
        logger.info("✅ Google Gemini LLM initialized (gemini-2.0-flash)")
        return llm
    except Exception as e:
        logger.warning(f"⚠️  Gemini init failed: {e}")
        return None


class FarmAdvisor:
    def __init__(self, farmer_name, crop_type, health_score, disease_detected,
                 npk_status, yield_prediction, language="hindi"):
        self.session_id = str(uuid.uuid4())
        self.farmer_name = farmer_name
        self.crop_type = crop_type
        self.health_score = health_score
        self.disease_detected = disease_detected
        self.npk_status = npk_status
        self.yield_prediction = yield_prediction
        self.language = language
        self.history = []

        self.system_prompt = f"""You are an Expert Indian Agricultural Advisor named "AgriScan AI Advisor".
Farmer Name: {self.farmer_name}
Crop: {self.crop_type}
Health Score: {self.health_score}%
Detected Disease: {self.disease_detected}
NPK Status: Nitrogen - {self.npk_status.get('nitrogen', 'Unknown')}, Phosphorus - {self.npk_status.get('phosphorus', 'Unknown')}, Potassium - {self.npk_status.get('potassium', 'Unknown')}
Predicted Yield: {self.yield_prediction} Tons/Ha

RULES FOR YOUR RESPONSES:
- You MUST respond ONLY in {self.language} (Hinglish is acceptable for Hindi).
- Give simple, practical, and highly specific advice.
- Avoid heavy technical jargon — use farmer-friendly language.
- Maintain a friendly, encouraging, and supportive tone.
- Keep the farmer's budget in mind; always suggest low-cost/organic solutions first.
- Actively reference the specific numbers provided (e.g., "Aapka health score {self.health_score}% hai...").
- Use emojis sparingly for warmth (🌾, ✅, ⚠️).
- Keep answers concise but complete — ideally under 200 words.
"""

        # ── Initialize LLM with priority: Groq → Gemini → None ───────────────
        self.llm = None
        self.llm_name = "none"

        # 1. Try Groq (Primary — fastest inference)
        self.llm = _create_groq_llm()
        if self.llm:
            self.llm_name = "groq"
        else:
            # 2. Fallback to Gemini
            self.llm = _create_gemini_llm()
            if self.llm:
                self.llm_name = "gemini"

        if self.llm:
            logger.info(f"🤖 FarmAdvisor session {self.session_id[:8]}… using {self.llm_name}")
        else:
            logger.warning(f"⚠️  FarmAdvisor session {self.session_id[:8]}… NO LLM — using rule-based fallback")

    def get_session_id(self) -> str:
        return self.session_id

    def get_quick_tips(self) -> list:
        if not self.llm:
            return get_fallback_tips(self.disease_detected, self.npk_status)

        try:
            prompt = (
                self.system_prompt +
                "\n\nBased on the above crop analysis, provide exactly 3 short, "
                "actionable bullet points (maximum 1 sentence each) for immediate "
                "action the farmer should take TODAY. Format as a simple list "
                "separated by newlines, with no intro/outro text."
            )
            messages = [SystemMessage(content=prompt)]
            response = self.llm.invoke(messages)

            # Parse list
            lines = [
                line.strip().lstrip('1234567890.-*• ')
                for line in response.content.strip().split('\n')
                if line.strip() and len(line.strip()) > 5
            ]
            return lines[:3] if len(lines) >= 3 else get_fallback_tips(self.disease_detected, self.npk_status)
        except Exception as e:
            logger.error(f"Failed to generate quick tips via {self.llm_name}: {e}")
            # Try fallback LLM
            backup = self._try_fallback_llm()
            if backup:
                try:
                    messages = [SystemMessage(content=prompt)]
                    response = backup.invoke(messages)
                    lines = [
                        line.strip().lstrip('1234567890.-*• ')
                        for line in response.content.strip().split('\n')
                        if line.strip() and len(line.strip()) > 5
                    ]
                    return lines[:3] if len(lines) >= 3 else get_fallback_tips(self.disease_detected, self.npk_status)
                except:
                    pass
            return get_fallback_tips(self.disease_detected, self.npk_status)

    def _try_fallback_llm(self):
        """If primary LLM fails, try the other one"""
        if self.llm_name == "groq":
            return _create_gemini_llm()
        elif self.llm_name == "gemini":
            return _create_groq_llm()
        return None

    def chat(self, message: str) -> str:
        if not self.llm:
            return "Maaf kijiye, abhi mera AI engine available nahi hai. Kripya baad mein try karein. 🙏"

        try:
            self.history.append(HumanMessage(content=message))
            messages = [SystemMessage(content=self.system_prompt)] + self.history
            response = self.llm.invoke(messages)
            self.history.append(AIMessage(content=response.content))
            return response.content
        except Exception as e:
            logger.error(f"Chat error ({self.llm_name}): {e}")
            # Try fallback
            backup = self._try_fallback_llm()
            if backup:
                try:
                    messages = [SystemMessage(content=self.system_prompt)] + self.history
                    response = backup.invoke(messages)
                    self.history.append(AIMessage(content=response.content))
                    return response.content
                except Exception as e2:
                    logger.error(f"Fallback chat also failed: {e2}")
            return "Network error ki wajah se main connect nahi kar pa raha hoon. Kripya dobara try karein. 🔄"

    def stream_chat(self, message: str) -> Generator[str, None, None]:
        if not self.llm:
            yield "Maaf kijiye, abhi mera AI engine available nahi hai. Kripya baad mein try karein. 🙏"
            return

        try:
            self.history.append(HumanMessage(content=message))
            messages = [SystemMessage(content=self.system_prompt)] + self.history

            full_response = ""
            for chunk in self.llm.stream(messages):
                token = chunk.content
                full_response += token
                yield token

            self.history.append(AIMessage(content=full_response))
        except Exception as e:
            logger.error(f"Stream Chat error ({self.llm_name}): {e}")
            # Try non-streaming fallback
            backup = self._try_fallback_llm()
            if backup:
                try:
                    messages = [SystemMessage(content=self.system_prompt)] + self.history
                    response = backup.invoke(messages)
                    self.history.append(AIMessage(content=response.content))
                    yield response.content
                    return
                except Exception as e2:
                    logger.error(f"Fallback stream also failed: {e2}")
            yield " [Connection Error — please retry] 🔄"
