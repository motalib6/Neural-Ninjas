import { useState, useEffect, useRef, useCallback } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
    MessageSquare, Send, Sparkles, Bot, User, Loader2,
    Lightbulb, Leaf, ChevronDown, Zap, Globe, Mic, X,
    RefreshCw, Wheat, Droplets, Bug
} from 'lucide-react';
import { useApp } from '../context/AppContext';
import { initChatSession, sendChatMessage } from '../services/api';

// ── Suggested quick questions ────────────────────────────────────────────────
const QUICK_QUESTIONS = [
    { icon: Wheat, text: "Meri fasal ka health kaisa hai?", color: "from-amber-400 to-orange-500" },
    { icon: Bug, text: "Koi bimari detect hui hai?", color: "from-red-400 to-pink-500" },
    { icon: Droplets, text: "NPK level kaise improve karein?", color: "from-blue-400 to-cyan-500" },
    { icon: Leaf, text: "Organic fertilizer kaunsa use karein?", color: "from-emerald-400 to-green-500" },
];

// ── Typing indicator component ───────────────────────────────────────────────
const TypingIndicator = () => (
    <motion.div
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        exit={{ opacity: 0, y: -10 }}
        className="flex items-start gap-3 mb-4"
    >
        <div className="w-9 h-9 rounded-xl bg-gradient-to-br from-emerald-400 to-teal-500 flex items-center justify-center shadow-lg shadow-emerald-200/50 shrink-0">
            <Bot className="w-5 h-5 text-white" />
        </div>
        <div className="bg-white/80 backdrop-blur-sm rounded-2xl rounded-tl-md px-5 py-3.5 shadow-md border border-emerald-100/50">
            <div className="flex gap-1.5 items-center">
                <motion.div
                    className="w-2 h-2 bg-emerald-400 rounded-full"
                    animate={{ y: [0, -6, 0] }}
                    transition={{ duration: 0.6, repeat: Infinity, delay: 0 }}
                />
                <motion.div
                    className="w-2 h-2 bg-emerald-500 rounded-full"
                    animate={{ y: [0, -6, 0] }}
                    transition={{ duration: 0.6, repeat: Infinity, delay: 0.15 }}
                />
                <motion.div
                    className="w-2 h-2 bg-emerald-600 rounded-full"
                    animate={{ y: [0, -6, 0] }}
                    transition={{ duration: 0.6, repeat: Infinity, delay: 0.3 }}
                />
                <span className="ml-2 text-xs text-emerald-600 font-medium">AI soch raha hai…</span>
            </div>
        </div>
    </motion.div>
);

// ── Single message bubble ────────────────────────────────────────────────────
const MessageBubble = ({ message, index }) => {
    const isUser = message.role === 'user';

    return (
        <motion.div
            initial={{ opacity: 0, y: 15, scale: 0.95 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            transition={{ delay: index * 0.05, type: 'spring', stiffness: 200 }}
            className={`flex items-start gap-3 mb-4 ${isUser ? 'flex-row-reverse' : ''}`}
        >
            {/* Avatar */}
            <motion.div
                whileHover={{ scale: 1.1, rotate: 5 }}
                className={`w-9 h-9 rounded-xl flex items-center justify-center shadow-lg shrink-0 ${isUser
                    ? 'bg-gradient-to-br from-violet-500 to-purple-600 shadow-violet-200/50'
                    : 'bg-gradient-to-br from-emerald-400 to-teal-500 shadow-emerald-200/50'
                    }`}
            >
                {isUser
                    ? <User className="w-5 h-5 text-white" />
                    : <Bot className="w-5 h-5 text-white" />
                }
            </motion.div>

            {/* Bubble */}
            <div
                className={`max-w-[80%] px-4 py-3 shadow-md text-sm leading-relaxed whitespace-pre-wrap ${isUser
                    ? 'bg-gradient-to-br from-violet-500 to-purple-600 text-white rounded-2xl rounded-tr-md'
                    : 'bg-white/80 backdrop-blur-sm text-gray-800 rounded-2xl rounded-tl-md border border-emerald-100/50'
                    }`}
            >
                {message.content}
                <div className={`text-[10px] mt-1.5 ${isUser ? 'text-violet-200' : 'text-gray-400'} text-right`}>
                    {message.time}
                </div>
            </div>
        </motion.div>
    );
};

// ── Main FarmChatBot Component ───────────────────────────────────────────────
const FarmChatBot = () => {
    const { userName, isConnected } = useApp();
    const [messages, setMessages] = useState([]);
    const [inputText, setInputText] = useState('');
    const [isLoading, setIsLoading] = useState(false);
    const [sessionId, setSessionId] = useState(null);
    const [quickTips, setQuickTips] = useState([]);
    const [isInitializing, setIsInitializing] = useState(false);
    const [llmStatus, setLlmStatus] = useState('connecting'); // connecting | groq | gemini | offline
    const [showScrollBtn, setShowScrollBtn] = useState(false);

    const messagesEndRef = useRef(null);
    const chatContainerRef = useRef(null);
    const inputRef = useRef(null);

    const scrollToBottom = useCallback(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
    }, []);

    useEffect(() => { scrollToBottom(); }, [messages, scrollToBottom]);

    // ── Handle scroll to show/hide "scroll down" button ─────────────────────
    const handleScroll = () => {
        if (!chatContainerRef.current) return;
        const { scrollTop, scrollHeight, clientHeight } = chatContainerRef.current;
        setShowScrollBtn(scrollHeight - scrollTop - clientHeight > 100);
    };

    // ── Initialize chat session on mount ─────────────────────────────────────
    const initSession = useCallback(async () => {
        if (!isConnected) {
            setLlmStatus('offline');
            return;
        }
        setIsInitializing(true);
        setLlmStatus('connecting');
        try {
            const data = await initChatSession({
                farmerName: userName || 'Farmer',
                crop: 'Rice',
                healthScore: 75,
                disease: 'Healthy',
                npk: { nitrogen: 'Optimal', phosphorus: 'Low', potassium: 'Optimal' },
                yieldPrediction: 3.5,
                language: 'hindi',
            });

            setSessionId(data.session_id);
            setQuickTips(data.quick_tips || []);
            setLlmStatus('groq'); // Backend tries Groq first

            const now = new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
            setMessages([{
                role: 'assistant',
                content: data.greeting || `Namaste ${userName || 'Farmer'}! 🌾\n\nMain aapka AI Farm Advisor hoon. Aap mujhse apni fasal, bimari, fertilizer, ya kisi bhi kheti se related sawaal pooch sakte hain.\n\nKya madad chahiye aaj?`,
                time: now,
            }]);
        } catch (err) {
            console.error('Chat init failed:', err);
            setLlmStatus('offline');
            const now = new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
            setMessages([{
                role: 'assistant',
                content: '⚠️ Backend server se connect nahi ho pa raha. Kripya backend start karein aur retry karein.',
                time: now,
            }]);
        } finally {
            setIsInitializing(false);
        }
    }, [isConnected, userName]);

    useEffect(() => { initSession(); }, [initSession]);

    // ── Send message ─────────────────────────────────────────────────────────
    const handleSend = async (text) => {
        const msg = (text || inputText).trim();
        if (!msg || isLoading || !sessionId) return;

        const now = new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });

        // Add user message
        setMessages(prev => [...prev, { role: 'user', content: msg, time: now }]);
        setInputText('');
        setIsLoading(true);

        try {
            const data = await sendChatMessage(sessionId, msg);
            const replyTime = new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
            setMessages(prev => [...prev, {
                role: 'assistant',
                content: data.response || 'Kripya dobara try karein.',
                time: replyTime,
            }]);
        } catch (err) {
            console.error('Chat error:', err);
            const replyTime = new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' });
            setMessages(prev => [...prev, {
                role: 'assistant',
                content: '❌ Network error — kripya dobara try karein ya backend check karein.',
                time: replyTime,
            }]);
        } finally {
            setIsLoading(false);
            inputRef.current?.focus();
        }
    };

    const handleKeyDown = (e) => {
        if (e.key === 'Enter' && !e.shiftKey) {
            e.preventDefault();
            handleSend();
        }
    };

    // ── Status badge color ───────────────────────────────────────────────────
    const statusConfig = {
        connecting: { color: 'bg-yellow-400', label: 'Connecting…', pulse: true },
        groq: { color: 'bg-emerald-400', label: 'Groq AI ⚡', pulse: false },
        gemini: { color: 'bg-blue-400', label: 'Gemini AI ✨', pulse: false },
        offline: { color: 'bg-red-400', label: 'Offline', pulse: true },
    };
    const status = statusConfig[llmStatus] || statusConfig.offline;

    return (
        <div className="flex flex-col h-[calc(100vh-80px)] bg-gradient-to-b from-emerald-50/50 via-white to-teal-50/30">

            {/* ── Header ──────────────────────────────────────────────────────── */}
            <motion.div
                initial={{ y: -20, opacity: 0 }}
                animate={{ y: 0, opacity: 1 }}
                className="relative overflow-hidden"
            >
                {/* Animated background pattern */}
                <div className="absolute inset-0 bg-gradient-to-r from-emerald-600 via-teal-600 to-green-600" />
                <div className="absolute inset-0 opacity-10">
                    <div className="absolute top-0 left-0 w-40 h-40 bg-white rounded-full -translate-x-1/2 -translate-y-1/2" />
                    <div className="absolute bottom-0 right-0 w-60 h-60 bg-white rounded-full translate-x-1/3 translate-y-1/3" />
                </div>

                <div className="relative px-5 py-4 flex items-center justify-between">
                    <div className="flex items-center gap-3">
                        <motion.div
                            whileHover={{ rotate: 360 }}
                            transition={{ duration: 0.6 }}
                            className="w-11 h-11 rounded-2xl bg-white/20 backdrop-blur-sm flex items-center justify-center border border-white/30"
                        >
                            <Sparkles className="w-6 h-6 text-white" />
                        </motion.div>
                        <div>
                            <h2 className="text-white font-bold text-lg tracking-tight">Farm Advisor AI</h2>
                            <div className="flex items-center gap-2 mt-0.5">
                                <span className={`w-2 h-2 rounded-full ${status.color} ${status.pulse ? 'animate-pulse' : ''}`} />
                                <span className="text-white/80 text-xs font-medium">{status.label}</span>
                            </div>
                        </div>
                    </div>

                    <div className="flex items-center gap-2">
                        <motion.button
                            whileHover={{ scale: 1.1 }}
                            whileTap={{ scale: 0.9 }}
                            onClick={initSession}
                            className="w-9 h-9 rounded-xl bg-white/15 backdrop-blur-sm flex items-center justify-center border border-white/20 hover:bg-white/25 transition-colors"
                            title="Restart chat"
                        >
                            <RefreshCw className="w-4 h-4 text-white" />
                        </motion.button>
                    </div>
                </div>

                {/* Decorative wave */}
                <svg className="absolute -bottom-px left-0 w-full h-4" viewBox="0 0 400 16" preserveAspectRatio="none">
                    <path d="M0,16 C100,0 300,0 400,16 L400,16 L0,16 Z" fill="white" fillOpacity="0.15" />
                </svg>
            </motion.div>

            {/* ── Quick Tips Banner ───────────────────────────────────────────── */}
            <AnimatePresence>
                {quickTips.length > 0 && messages.length <= 1 && (
                    <motion.div
                        initial={{ height: 0, opacity: 0 }}
                        animate={{ height: 'auto', opacity: 1 }}
                        exit={{ height: 0, opacity: 0 }}
                        className="overflow-hidden"
                    >
                        <div className="px-4 py-3 bg-gradient-to-r from-amber-50 to-yellow-50 border-b border-amber-100/50">
                            <div className="flex items-center gap-2 mb-2">
                                <Lightbulb className="w-4 h-4 text-amber-500" />
                                <span className="text-xs font-bold text-amber-700 uppercase tracking-wider">Quick Tips</span>
                            </div>
                            <div className="space-y-1.5">
                                {quickTips.map((tip, i) => (
                                    <motion.div
                                        key={i}
                                        initial={{ x: -20, opacity: 0 }}
                                        animate={{ x: 0, opacity: 1 }}
                                        transition={{ delay: i * 0.1 }}
                                        className="flex items-start gap-2 text-xs text-amber-800"
                                    >
                                        <Zap className="w-3 h-3 text-amber-500 mt-0.5 shrink-0" />
                                        <span>{tip}</span>
                                    </motion.div>
                                ))}
                            </div>
                        </div>
                    </motion.div>
                )}
            </AnimatePresence>

            {/* ── Messages area ───────────────────────────────────────────────── */}
            <div
                ref={chatContainerRef}
                onScroll={handleScroll}
                className="flex-1 overflow-y-auto px-4 py-4 space-y-1 scroll-smooth custom-scrollbar"
            >
                {isInitializing ? (
                    <div className="flex flex-col items-center justify-center h-full gap-4">
                        <motion.div
                            animate={{ rotate: 360 }}
                            transition={{ duration: 2, repeat: Infinity, ease: 'linear' }}
                            className="w-16 h-16 rounded-2xl bg-gradient-to-br from-emerald-400 to-teal-500 flex items-center justify-center shadow-xl shadow-emerald-200/50"
                        >
                            <Sparkles className="w-8 h-8 text-white" />
                        </motion.div>
                        <div className="text-center">
                            <p className="text-sm font-semibold text-gray-700">AI Farm Advisor ko ready kar rahe hain…</p>
                            <p className="text-xs text-gray-400 mt-1">Groq + Gemini engine initialize ho raha hai</p>
                        </div>
                    </div>
                ) : (
                    <>
                        {messages.map((msg, i) => (
                            <MessageBubble key={i} message={msg} index={i} />
                        ))}
                        <AnimatePresence>
                            {isLoading && <TypingIndicator />}
                        </AnimatePresence>
                        <div ref={messagesEndRef} />
                    </>
                )}
            </div>

            {/* ── Scroll-to-bottom button ─────────────────────────────────────── */}
            <AnimatePresence>
                {showScrollBtn && (
                    <motion.button
                        initial={{ scale: 0 }}
                        animate={{ scale: 1 }}
                        exit={{ scale: 0 }}
                        onClick={scrollToBottom}
                        className="absolute bottom-32 right-4 w-9 h-9 rounded-full bg-white shadow-lg border border-gray-200 flex items-center justify-center hover:bg-gray-50 z-10"
                    >
                        <ChevronDown className="w-4 h-4 text-gray-600" />
                    </motion.button>
                )}
            </AnimatePresence>

            {/* ── Quick questions grid ────────────────────────────────────────── */}
            <AnimatePresence>
                {!isLoading && messages.length <= 2 && sessionId && (
                    <motion.div
                        initial={{ y: 20, opacity: 0 }}
                        animate={{ y: 0, opacity: 1 }}
                        exit={{ y: 20, opacity: 0 }}
                        className="px-4 pb-2"
                    >
                        <div className="grid grid-cols-2 gap-2">
                            {QUICK_QUESTIONS.map((q, i) => {
                                const Icon = q.icon;
                                return (
                                    <motion.button
                                        key={i}
                                        whileHover={{ scale: 1.03, y: -2 }}
                                        whileTap={{ scale: 0.97 }}
                                        onClick={() => handleSend(q.text)}
                                        className="flex items-center gap-2 px-3 py-2.5 rounded-xl bg-white border border-gray-100 shadow-sm hover:shadow-md transition-all text-left group"
                                    >
                                        <div className={`w-7 h-7 rounded-lg bg-gradient-to-br ${q.color} flex items-center justify-center shrink-0`}>
                                            <Icon className="w-3.5 h-3.5 text-white" />
                                        </div>
                                        <span className="text-xs text-gray-600 font-medium leading-tight group-hover:text-gray-900 transition-colors">
                                            {q.text}
                                        </span>
                                    </motion.button>
                                );
                            })}
                        </div>
                    </motion.div>
                )}
            </AnimatePresence>

            {/* ── Input bar ───────────────────────────────────────────────────── */}
            <div className="px-4 pb-4 pt-2 bg-white/80 backdrop-blur-lg border-t border-gray-100">
                <div className="flex items-end gap-2">
                    <div className="flex-1 relative">
                        <textarea
                            ref={inputRef}
                            value={inputText}
                            onChange={(e) => setInputText(e.target.value)}
                            onKeyDown={handleKeyDown}
                            placeholder={sessionId ? "Apna sawaal yahan likhein…" : "Connecting…"}
                            disabled={!sessionId || isLoading}
                            rows={1}
                            className="w-full px-4 py-3 pr-12 text-sm bg-gray-50/80 border border-gray-200 rounded-2xl focus:outline-none focus:ring-2 focus:ring-emerald-400/50 focus:border-emerald-400 placeholder:text-gray-400 resize-none disabled:opacity-50 transition-all"
                            style={{ minHeight: '46px', maxHeight: '120px' }}
                            onInput={(e) => {
                                e.target.style.height = 'auto';
                                e.target.style.height = Math.min(e.target.scrollHeight, 120) + 'px';
                            }}
                        />
                    </div>
                    <motion.button
                        whileHover={{ scale: 1.05 }}
                        whileTap={{ scale: 0.9 }}
                        onClick={() => handleSend()}
                        disabled={!inputText.trim() || isLoading || !sessionId}
                        className="w-11 h-11 rounded-xl bg-gradient-to-br from-emerald-500 to-teal-600 text-white flex items-center justify-center shadow-lg shadow-emerald-200/50 hover:shadow-xl hover:shadow-emerald-300/50 transition-all disabled:opacity-40 disabled:shadow-none shrink-0"
                    >
                        {isLoading
                            ? <Loader2 className="w-5 h-5 animate-spin" />
                            : <Send className="w-5 h-5" />
                        }
                    </motion.button>
                </div>
                <p className="text-[10px] text-center text-gray-400 mt-2">
                    Powered by Groq LLaMA 3.3 + Google Gemini 2.0 Flash ⚡
                </p>
            </div>
        </div>
    );
};

export default FarmChatBot;
