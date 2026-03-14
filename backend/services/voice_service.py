import os
import tempfile
import logging

try:
    import whisper
    from gtts import gTTS
except ImportError:
    pass

logger = logging.getLogger("AgriScan.VoiceService")

def cleanup_audio_file(path: str):
    """Deletes temp file safely"""
    try:
        if os.path.exists(path):
            os.remove(path)
    except Exception as e:
        logger.error(f"Failed to cleanup audio file {path}: {e}")

class SpeechToText:
    def __init__(self):
        self.model = None
        try:
            # We load the model lazily or at init depending on memory constraints.
            # Loading at init ensures low latency during api call.
            self.model = whisper.load_model("base")
        except Exception as e:
            logger.error(f"Whisper initialization failed: {e}")

    def transcribe(self, audio_file_path: str) -> dict:
        if not self.model:
            return {"transcript": "", "error": "Whisper not installed or failed to load"}
            
        try:
            result = self.model.transcribe(audio_file_path)
            return {
                "transcript": result["text"],
                "language": result.get("language", "hi"),
                "confidence": 0.95 # Base whisper doesn't give confidence directly for the whole text in a simple way
            }
        except Exception as e:
            logger.error(f"Transcription error: {e}")
            return {"transcript": "", "error": str(e)}


class TextToSpeech:
    def __init__(self):
        self.lang_map = {
            "hindi": "hi",
            "marathi": "mr",
            "english": "en",
            "punjabi": "pa"
        }

    def synthesize(self, text: str, language: str, output_path: str) -> str:
        lang_code = self.lang_map.get(language.lower(), "hi")
        
        try:
            tts = gTTS(text=text, lang=lang_code, slow=False)
            tts.save(output_path)
            return output_path
        except Exception as e:
            logger.error(f"gTTS network error: {e}")
            
            # Offline fallback (pyttsx3)
            try:
                import pyttsx3
                engine = pyttsx3.init()
                engine.save_to_file(text, output_path)
                engine.runAndWait()
                return output_path
            except ImportError:
                return ""
            except Exception as pe:
                logger.error(f"Offline TTS also failed: {pe}")
                return ""
