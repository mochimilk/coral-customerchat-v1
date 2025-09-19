import React, { useState, useEffect } from 'react';
import { 
  Button, 
  Spinner, 
  Body1, 
  Caption1,
  Divider
} from '@fluentui/react-components';
import { 
  Add20Regular, 
  Chat20Regular
} from '@fluentui/react-icons';
import { historyList } from '../../api/api';
import { Conversation } from '../../types/AppTypes';
import { useChatContext } from '../../contexts/ChatContext';
import './ChatHistory.css';

const ChatHistory: React.FC = () => {
  const {
    selectedConversationId,
    setSelectedConversationId,
    refreshChatHistory,
    triggerHistoryRefresh,
    setIsNewChat,
    conversations,
    setConversations,
    isLoadingConversation
  } = useChatContext();

  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Load conversations on component mount and when refresh is triggered
  useEffect(() => {
    console.log('[ChatHistory] Component mounting/refresh detected. Loading conversations...');
    loadConversations();
  }, [triggerHistoryRefresh]);

  const loadConversations = async () => {
    try {
      setLoading(true);
      setError(null);
      console.log('[ChatHistory] Loading conversations...');
      
      // Revert back to working API endpoint
      const response = await historyList(0);
      console.log('[ChatHistory] Conversations loaded:', response?.length || 0, 'conversations');
      
      // Convert the API response to the format expected by context
      const formattedConversations = (response || []).map(conv => ({
        id: conv.id,
        title: conv.title,
        date: conv.date,
        updatedAt: conv.updatedAt
      }));
      
      setConversations(formattedConversations);
      console.log('[ChatHistory] Conversations set in context');
    } catch (err) {
      console.error('[ChatHistory] Failed to load conversations:', err);
      setError('Failed to load conversations. Please try again.');
      setConversations([]);
    } finally {
      setLoading(false);
    }
  };

  const handleConversationClick = (conversation: { id: string; title: string; date: string; updatedAt?: string }) => {
    // Don't allow clicking while a conversation is loading
    if (isLoadingConversation) {
      return;
    }
    
    console.log('Conversation clicked:', conversation);
    setSelectedConversationId(conversation.id);
    setIsNewChat(false);
  };

  const handleNewChatClick = () => {
    // Don't allow new chat while loading
    if (isLoadingConversation) {
      return;
    }
    
    console.log('New chat clicked');
    setSelectedConversationId(null);
    setIsNewChat(true);
  };

  const formatDate = (dateString: string) => {
    try {
      const date = new Date(dateString);
      const now = new Date();
      const diffTime = Math.abs(now.getTime() - date.getTime());
      const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

      if (diffDays === 1) {
        return 'Today';
      } else if (diffDays === 2) {
        return 'Yesterday';
      } else if (diffDays <= 7) {
        return `${diffDays - 1} days ago`;
      } else {
        return date.toLocaleDateString();
      }
    } catch (error) {
      return dateString;
    }
  };

  const renderConversationItem = (conversation: { id: string; title: string; date: string; updatedAt?: string }) => {
    const isSelected = selectedConversationId === conversation.id;
    const isCurrentlyLoading = isLoadingConversation && isSelected;
    
    return (
      <div
        key={conversation.id}
        className={`conversation-item ${isSelected ? 'selected' : ''} ${isLoadingConversation && !isSelected ? 'disabled' : ''}`}
        onClick={() => handleConversationClick(conversation)}
        style={{ 
          cursor: isLoadingConversation && !isSelected ? 'not-allowed' : 'pointer',
          opacity: isLoadingConversation && !isSelected ? 0.6 : 1
        }}
      >
        <div className="conversation-header">
          {isCurrentlyLoading ? (
            <div style={{ 
              width: '20px', 
              height: '20px', 
              display: 'flex', 
              alignItems: 'center', 
              justifyContent: 'center' 
            }}>
              <div style={{
                width: '16px',
                height: '16px',
                border: '2px solid #f3f3f3',
                borderTop: '2px solid #0078d4',
                borderRadius: '50%',
                animation: 'spin 1s linear infinite'
              }}></div>
            </div>
          ) : (
            <Chat20Regular className="conversation-icon" />
          )}
          <div className="conversation-info">
            <Body1 className="conversation-title" truncate>
              {conversation.title}
            </Body1>
          </div>
        </div>
        <Caption1 className="conversation-date">
          {formatDate(conversation.updatedAt || conversation.date)}
        </Caption1>
      </div>
    );
  };

  if (loading) {
    return (
      <div className="chat-history-container">
        <div className="chat-history-list">
          <div className="loading-container">
            <Spinner size="medium" />
            <Body1>Loading conversations...</Body1>
          </div>
        </div>
      </div>
    );
  }

  if (error) {
    return (
      <div className="chat-history-container">
        <div className="chat-history-list">
          <div className="error-container">
            <Body1>{error}</Body1>
            <Button
              appearance="secondary"
              onClick={() => {
                setError(null);
                loadConversations();
              }}
            >
              Retry
            </Button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="chat-history-container">
      <div className="chat-history-list">
        {conversations.length === 0 ? (
          <div className="initial-msg">
            <span>No conversations yet</span>
            <span>Start a new chat to begin</span>
          </div>
        ) : (
          conversations.map((conversation) => 
            renderConversationItem(conversation)
          )
        )}
      </div>
    </div>
  );
};

export default ChatHistory;