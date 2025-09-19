import axios from 'axios';

// Define interface for chat messages
export interface ChatMessage {
  role: 'user' | 'assistant';
  content: string;
  id?: string;
  timestamp?: string;
}

// Interface for a conversation
export interface Conversation {
  conversation_id: string;
  title: string;
  created_at: string;
  messages: ChatMessage[];
}

// Response from send message API
interface SendMessageResponse {
  assistant_response: string;
  conversation_id: string;
  history_metadata?: {
    id: string;
    title: string;
    date: string;
    isNewConversation: boolean;
  };
  assistant_message?: {
    id: string;
    role: string;
    content: string;
    createdAt: string;
  };
  success?: boolean;
}

// History response
interface HistoryResponse {
  conversations: Conversation[];
}

// Extend Window interface to include our global variable
declare global {
  interface Window {
    APP_API_BASE_URL?: string;
  }
}

class ChatService {
  private apiBaseUrl: string;

  constructor() {
    // Get API URL from environment or fallback to default
    const apiBaseUrl = import.meta.env.VITE_API_BASE_URL || window.APP_API_BASE_URL || '/api';
    
    console.log('Environment variables:', {
      VITE_API_BASE_URL: import.meta.env.VITE_API_BASE_URL,
      APP_API_BASE_URL: window.APP_API_BASE_URL,
      Final_API_URL: apiBaseUrl
    });
    
    this.apiBaseUrl = apiBaseUrl;
    console.log('API Base URL:', this.apiBaseUrl);
  }

  /**
   * Send a message to the backend and get a response
   */
  async sendMessage(userId: string, userInput: string, conversationId?: string): Promise<SendMessageResponse> {
    try {
      const response = await axios.post(`${this.apiBaseUrl}/simple-chat`, {
        user_id: userId,
        user_input: userInput,
        conversation_id: conversationId
      });
      return response.data;
    } catch (error) {
      console.error('Error sending message:', error);
      throw new Error('Failed to send message to the chat service');
    }
  }

  /**
   * Get user chat history
   */
  async getUserHistory(userId: string): Promise<ChatMessage[]> {
    try {
      const response = await axios.get<HistoryResponse>(`${this.apiBaseUrl}/user-history/${userId}`);
      
      // If there are no conversations, return empty array
      if (!response.data.conversations || response.data.conversations.length === 0) {
        return [];
      }
      
      // Get the most recent conversation
      const latestConversation = response.data.conversations.sort((a: Conversation, b: Conversation) => {
        return new Date(b.created_at).getTime() - new Date(a.created_at).getTime();
      })[0];
      
      return latestConversation.messages || [];
    } catch (error) {
      console.error('Error fetching chat history:', error);
      throw new Error('Failed to fetch chat history');
    }
  }

  /**
   * Clear user chat history
   */
  async clearChatHistory(userId: string): Promise<void> {
    try {
      await axios.delete(`${this.apiBaseUrl}/clear-history/${userId}`);
    } catch (error) {
      console.error('Error clearing chat history:', error);
      throw new Error('Failed to clear chat history');
    }
  }
}

// Export a singleton instance
export const chatService = new ChatService(); 