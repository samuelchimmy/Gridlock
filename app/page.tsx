'use client';

import { useEffect } from 'react';

export default function Home() {
  useEffect(() => {
    window.location.replace('/index.html');
  }, []);

  return (
    <div className="min-h-screen bg-[#111118] flex items-center justify-center text-slate-400 font-mono text-sm">
      <div className="flex flex-col items-center gap-3">
        <div className="w-10 h-10 border-4 border-indigo-500 border-t-transparent rounded-full animate-spin"></div>
        <span>Initializing Gridlock...</span>
      </div>
    </div>
  );
}
