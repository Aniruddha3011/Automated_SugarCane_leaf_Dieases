import React, { useState } from 'react';
import Navbar from './components/Navbar';
import Dashboard from './pages/Dashboard';
import Footer from './components/Footer';

export default function App() {
  const [activeModel, setActiveModel] = useState('ResNet50');
  const [isOnline, setIsOnline] = useState(true);

  const handleStatusUpdate = (model, online) => {
    setActiveModel(model);
    setIsOnline(online);
  };

  return (
    <div className="bg-canvas">
      <Navbar activeModel={activeModel} isOnline={isOnline} />
      <Dashboard onStatusUpdate={handleStatusUpdate} />
      <Footer />
    </div>
  );
}
