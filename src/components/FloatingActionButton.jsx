import { useRef, useState } from 'react';
import { Loader2, WifiOff, X, AlertCircle } from 'lucide-react';
import { useApp } from '../context/AppContext';
import { uploadScan } from '../services/api';
import ThreeDIcon from './ThreeDIcon';
import drone3d from '../assets/3d/drone.png';

const FloatingActionButton = () => {
    const { t, setSelectedScan, setCurrentView, isConnected, connectionError,
            retryConnection, userName, language } = useApp();
    const fileInputRef = useRef(null);
    const [isUploading, setIsUploading] = useState(false);
    const [error, setError] = useState(null);

    const dismissError = () => setError(null);

    const handleClick = () => {
        if (!isConnected) {
            setError('Backend is offline. ' + (connectionError || 'Start it first.'));
            retryConnection();
            return;
        }
        setError(null);
        fileInputRef.current?.click();
    };

    const handleFileChange = async (event) => {
        const file = event.target.files?.[0];
        if (!file) return;

        setIsUploading(true);
        setError(null);
        try {
            const result = await uploadScan(file, userName || 'Farmer', language);

            setSelectedScan({
                id: result.scan_id,
                fieldName: 'New Drone Scan',
                date: new Date().toISOString(),
                healthScore: result.health_score,
                status: result.pest_detections?.length > 0 ? 'critical' : 'healthy',
                ...result,
            });
            setCurrentView('report');
        } catch (err) {
            const msg = err.friendlyMessage
                || err.response?.data?.detail
                || err.message
                || 'Upload failed. Make sure the backend is running.';
            setError(typeof msg === 'object' ? JSON.stringify(msg) : msg);
        } finally {
            setIsUploading(false);
            if (fileInputRef.current) fileInputRef.current.value = '';
        }
    };

    return (
        <>
            {/* Error / offline banner */}
            {error && (
                <div className="fixed bottom-32 left-4 right-4 z-50 bg-red-600 text-white rounded-2xl p-4 shadow-2xl flex items-start gap-3 animate-slide-up">
                    <AlertCircle className="w-5 h-5 shrink-0 mt-0.5" />
                    <p className="text-sm font-semibold flex-1 leading-snug">{error}</p>
                    <button onClick={dismissError} className="shrink-0">
                        <X className="w-4 h-4" />
                    </button>
                </div>
            )}

            {/* Offline indicator badge */}
            {!isConnected && !isUploading && (
                <div className="fixed bottom-32 right-6 z-50 bg-orange-500 text-white text-[11px] font-bold px-2 py-1 rounded-full shadow-lg flex items-center gap-1">
                    <WifiOff className="w-3 h-3" /> Offline
                </div>
            )}

            <input
                type="file"
                ref={fileInputRef}
                onChange={handleFileChange}
                accept="image/*"
                className="hidden"
            />
            <button
                onClick={handleClick}
                disabled={isUploading}
                className={`group fixed bottom-6 right-6 w-20 h-20 rounded-full shadow-[0_10px_35px_rgba(16,185,129,0.4)] flex items-center justify-center transition-all duration-300 hover:scale-110 active:scale-95 z-50 perspective-1000 ${isUploading ? 'bg-gray-400' : 'bg-gradient-to-br from-white to-primary-50 border-4 border-white/50'}`}
                aria-label={t('newScan')}
            >
                {isUploading ? (
                    <Loader2 className="w-8 h-8 animate-spin text-primary-600" />
                ) : (
                    <div className="w-full h-full p-1 relative overflow-hidden rounded-full group-hover:rotate-12 transition-transform duration-500">
                        {/* 3D Drone Image */}
                        <img
                            src={drone3d}
                            alt="Scan Field"
                            className="w-full h-full object-contain drop-shadow-lg animate-float-3d"
                        />

                        {/* Scanner Beam Animation Overlay */}
                        <div className="absolute inset-0 w-full h-full pointer-events-none overflow-hidden rounded-full">
                            <div className="w-full h-3 bg-gradient-to-r from-transparent via-cyan-400/80 to-transparent blur-sm animate-scan-beam absolute top-0 left-0 shadow-[0_0_15px_rgba(34,211,238,0.8)]"></div>
                        </div>
                    </div>
                )}

                {/* Tooltip */}
                <div className="absolute right-full mr-4 bg-gray-900/90 backdrop-blur-md text-white text-sm font-semibold py-1 px-3 rounded-lg opacity-0 invisible group-hover:opacity-100 group-hover:visible transition-all duration-300 whitespace-nowrap shadow-xl">
                    {t('newScan')}
                </div>
            </button>
        </>
    );
};

export default FloatingActionButton;
