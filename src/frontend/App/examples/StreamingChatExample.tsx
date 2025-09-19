import React from 'react';
import Chat from '../modules/Chat';
import { streamAdapter } from '../services/streamAdapterService';

/**
 * Example showing how to use the streaming Chat component with your existing non-streaming backend
 * This simulates streaming by breaking the backend response into chunks
 */
const StreamingChatExample: React.FC = () => {
  // This adapter function converts your backend to work with the streaming interface
  const handleStreamingMessage = (input: string, history: { role: string; content: string }[]) => {
    // Use our stream adapter to convert regular responses to streaming
    const userId = 'user123'; // Replace with actual user ID
    return streamAdapter.streamResponse(userId, input, history);
  };

  return (
    <div style={{ height: '600px', maxWidth: '800px', margin: '0 auto' }}>
      <h1>Streaming Chat Example</h1>
      <p>This example simulates streaming with your existing backend</p>
      
      <Chat 
        userId="user123"
        onSendMessageStream={handleStreamingMessage}
        // If you want to use your backend's history functions
        // onLoadHistory={userId => chatService.getUserHistory(userId)}
        // onClearHistory={userId => chatService.clearChatHistory(userId)}
      />
    </div>
  );
};

export default StreamingChatExample; 