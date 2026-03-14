import { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { translations } from '../mockData';
import { getDashboardStats, checkBackendHealth } from '../services/api';

const AppContext = createContext();

export const useApp = () => {
    const context = useContext(AppContext);
    if (!context) throw new Error('useApp must be used within AppProvider');
    return context;
};

export const AppProvider = ({ children }) => {
    const [language, setLanguage] = useState('en');
    const [currentView, setCurrentView] = useState('dashboard');
    const [selectedScan, setSelectedScan] = useState(null);
    const [mapLayer, setMapLayer] = useState('rgb');
    const [apiStats, setApiStats] = useState(null);
    const [isConnected, setIsConnected] = useState(false);
    const [connectionError, setConnectionError] = useState(null);
    const [userName, setUserName] = useState('');

    const connectToBackend = useCallback(async () => {
        // Step 1: lightweight ping
        const alive = await checkBackendHealth();
        if (!alive) {
            setIsConnected(false);
            setConnectionError(
                'Backend offline — start it: cd backend && uvicorn main:app --reload'
            );
            return;
        }

        // Step 2: fetch stats
        const stats = await getDashboardStats();
        if (stats) {
            setApiStats(stats);
            setIsConnected(true);
            setConnectionError(null);
        } else {
            setIsConnected(true);   // backend alive but stats endpoint failed — still usable
            setConnectionError(null);
        }
    }, []);

    // Initial connect on mount
    useEffect(() => { connectToBackend(); }, [connectToBackend]);

    // Auto-retry every 10 s while disconnected
    useEffect(() => {
        if (isConnected) return;
        const id = setInterval(connectToBackend, 10000);
        return () => clearInterval(id);
    }, [isConnected, connectToBackend]);

    const t = (key) => translations[language]?.[key] || translations.en[key] || key;

    const value = {
        language, setLanguage,
        currentView, setCurrentView,
        selectedScan, setSelectedScan,
        mapLayer, setMapLayer,
        t,
        apiStats,
        isConnected,
        connectionError,
        retryConnection: connectToBackend,
        userName, setUserName,
    };

    return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
};
