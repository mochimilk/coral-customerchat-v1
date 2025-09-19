import React from 'react';
import Chat from '../modules/Chat';
import { chatService } from '../services/chatService';

/**
 * Example showing how to use the Chat component with your existing backend
 * This adapts your current non-streaming backend to work with the new Chat component
 */
const ChatExample: React.FC = () => {
  // You can use this adapter function to convert your existing backend to work with the new Chat
  const handleSendMessage = async (input: string, history: { role: string; content: string }[]) => {
    // Here we're using the existing chatService to send the message
    const userId = 'user123'; // Replace with actual user ID
    
    // Use the last conversation ID if available
    const lastAssistantMessage = history.filter(msg => msg.role === 'assistant').pop();
    const conversationId = lastAssistantMessage ? 
      (lastAssistantMessage as any).conversation_id : 
      undefined;
    
    // Call the existing service
    const response = await chatService.sendMessage(userId, input, conversationId);
    
    // Return just the text part of the response
    return response.assistant_response;
  };

  return (
    <div style={{ height: '600px', maxWidth: '800px', margin: '0 auto' }}>
      <h1>Chat Example</h1>
      
      <Chat 
        userId="user123"
        onSendMessage={handleSendMessage} 
        // If you want to use your backend's history functions
        // onLoadHistory={userId => chatService.getUserHistory(userId)}
        // onClearHistory={userId => chatService.clearChatHistory(userId)}
      />
    </div>
  );
};

export default ChatExample; 