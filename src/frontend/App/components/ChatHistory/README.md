# ChatHistory Component

This component provides the chat history functionality for the Coral UI Components application.

## Features

- ✅ **Conversation List**: Displays all user conversations with titles and timestamps
- ✅ **New Chat Button**: Initiates new conversations
- ✅ **Conversation Selection**: Click to load a conversation into the main chat interface
- ✅ **Loading States**: Shows appropriate loading indicators
- ✅ **Error Handling**: Graceful error handling with retry functionality
- ✅ **Context Integration**: Uses React Context for state management across components
- ✅ **Responsive Design**: Adapts to different screen sizes

## Architecture

### Components
- `ChatHistory.tsx` - Main component that renders the conversation list
- `ChatHistory.css` - Styling for the chat history interface

### Context Integration
- Uses `ChatContext` for managing conversation state
- Automatically refreshes when new conversations are created
- Integrates with the main chat interface for seamless experience

### API Integration
- Connects to backend `/history/list` endpoint
- Handles conversation loading and error states
- Supports pagination (currently loads first 25 conversations)

## Usage

The component is integrated into `PanelRightFirst` and appears in the right sidebar of the application.

```tsx
import ChatHistory from './components/ChatHistory/ChatHistory';

// Component is now integrated via context - no props needed
<ChatHistory />
```

## State Management

The component uses the `ChatContext` for:
- `selectedConversationId` - Currently selected conversation
- `triggerHistoryRefresh` - Trigger to refresh conversation list
- `setSelectedConversationId` - Function to select a conversation
- `setIsNewChat` - Function to indicate new chat mode

## Future Enhancements

- [ ] **Conversation Management**: Rename, delete, and organize conversations
- [ ] **Search/Filter**: Search through conversation history
- [ ] **Pagination**: Load more conversations as user scrolls
- [ ] **Conversation Previews**: Show message previews in the list
- [ ] **Keyboard Navigation**: Support keyboard shortcuts for navigation

## Integration Points

### With Main Chat Interface
- Selecting a conversation loads its messages into the main chat
- Starting a new chat clears the conversation and enables new chat mode
- New conversations are automatically added to the history

### With Backend
- Uses existing `historyList()` API function
- Integrates with conversation management endpoints
- Supports the existing authentication system 