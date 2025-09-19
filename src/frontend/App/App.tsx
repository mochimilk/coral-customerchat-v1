import CoralShellColumn from "./components/Layout/CoralShellColumn";
import CoralShellRow from "./components/Layout/CoralShellRow";
import PanelLeft from "./components/Panels/PanelLeft.js";
import {
  Avatar,
  Button,
  ToggleButton,
  ToolbarDivider,
} from "@fluentui/react-components";
import {
  AppGeneric20Regular,
  Attach20Regular,
  MoreHorizontalRegular,
  Send20Regular,
  Sparkle20Filled,
} from "@fluentui/react-icons";
import Header from "./components/Header/Header";
import "./index.css";
import Content from "./components/Content/Content";
import ContentToolbar from "./components/Content/ContentToolbar";
import {
  Bookmark,
  DocumentSparkle,
  DrawerArrowDownload,
  History,
  Search,
  Sparkle,
} from "./imports/bundleicons";
import PanelRightFourth from "./PanelRightFourth";
import HeaderTools from "./components/Header/HeaderTools";
import PanelRightToggles from "./components/Header/PanelRightToggles";
import PanelRightThird from "./PanelRightThird";
import PanelRightSecond from "./PanelRightSecond";
import PanelRightFirst from "./PanelRightFirst";
import PanelLeftToolbar from "./components/Panels/PanelLeftToolbar";
import Chat from "./modules/Chat";
import { chatService } from "./services/chatService";
import { useState } from "react";
import { ChatProvider, useChatContext } from "./contexts/ChatContext";
import { historyGenerate } from "./api/api";

// Coral App Shell — Primary Layout
// This file defines the structural framework of the Coral interface.
// It wires together shared system components: header, panels, content shell, and modules.
// All interactive behaviors and data logic are delegated to encapsulated components.

const AppContent: React.FC = () => {
  const [userId] = useState('user123');
  const { 
    selectedConversationId, 
    setSelectedConversationId, 
    refreshChatHistory,
    isNewChat,
    setIsNewChat,
    addNewConversation
  } = useChatContext();

  // This function handles sending messages - simplified to always use historyGenerate
  const handleSendMessage = async (input: string, history: { role: string; content: string }[]) => {
    try {
      console.log('[App] Sending message:', { input, conversationId: selectedConversationId, isNewChat });
      
      // Set flag to prevent loading when conversation ID changes (for new conversations)
      if (isNewChat || !selectedConversationId) {
        (window as any).setCreatingNewConversation?.(true);
      }
      
      const abortController = new AbortController();
      
      // Convert the history format to match ChatMessage type
      const formattedMessages = [...history, { role: 'user' as const, content: input }].map((msg, index) => ({
        id: `msg-${Date.now()}-${index}`,
        role: msg.role as 'user' | 'assistant',
        content: msg.content
      }));
      
      // Always use historyGenerate, but pass conversationId for existing conversations
      const response = await historyGenerate(
        { messages: formattedMessages },
        abortController.signal,
        selectedConversationId || undefined  // Pass conversationId if we have one
      );
      
      if (response.ok) {
        const data = await response.json();
        console.log('[App] historyGenerate response:', data);
        
        // Handle history metadata for new conversations
        if (data.history_metadata && data.history_metadata.isNewConversation) {
          const newConversation = {
            id: data.history_metadata.id,
            title: data.history_metadata.title,
            date: data.history_metadata.date,
          };
          
          // Add the new conversation to the chat history panel
          addNewConversation(newConversation);
          
          // IMPORTANT: Set conversation ID first while still in new chat mode
          // This prevents triggering the "load conversation" logic
          setSelectedConversationId(data.history_metadata.id);
          
          // Then exit new chat mode
          setIsNewChat(false);
          
          console.log('[App] New conversation created:', newConversation);
        }
        
        // Clear the flag after everything is set up
        if (isNewChat || !selectedConversationId) {
          setTimeout(() => {
            (window as any).setCreatingNewConversation?.(false);
          }, 100);
        }
        
        return data.answer || "I received your message.";
      } else {
        console.error('[App] historyGenerate failed:', response.status, response.statusText);
        return "Sorry, there was an error processing your request.";
      }
    } catch (error) {
      console.error('Error sending message:', error);
      
      // Clear flag if there was an error
      if (isNewChat || !selectedConversationId) {
        (window as any).setCreatingNewConversation?.(false);
      }
      
      return "Sorry, there was an error processing your request.";
    }
  };

  return (
    <CoralShellColumn>
      {/* HEADER */}
      {/* Global bar for identity, session tools, and feature toggles */}

      <Header
      title="Microsoft"
      subtitle="Coral"
      logo={null}>

        <HeaderTools>
          <Avatar />
          <ToolbarDivider />

          {/* Panel visibility toggles — linked to right side modules */}
          <PanelRightToggles>
            <ToggleButton appearance="subtle" icon={<History />} />
            <ToggleButton appearance="subtle" icon={<DocumentSparkle />} />
            <ToggleButton appearance="subtle" icon={<Bookmark />} />
            <ToggleButton appearance="subtle" icon={<DrawerArrowDownload />} />
          </PanelRightToggles>
        </HeaderTools>
      </Header>

      <CoralShellRow>
        {/* PANEL LEFT */}
        {/* Resizable navigation or filter rail */}
        <div style={{ flexShrink: 0, display: "flex", overflow: "hidden" }}>
          <PanelLeft
          panelWidth={280}
          panelResize={true}>
            <PanelLeftToolbar panelTitle="Panel Left" panelIcon={null} />
          </PanelLeft>
        </div>

        {/* MAIN CONTENT AREA */}
        {/* Dynamic workspace where tools, features, and modules are rendered */}
        <Content>
          <ContentToolbar panelTitle="Copilot" panelIcon={<Sparkle20Filled />}>
            <Button appearance="subtle" icon={<Search />} />
            <ToolbarDivider />
            <Button appearance="subtle" icon={<MoreHorizontalRegular />} />
          </ContentToolbar>

          {/* Chat Module (LLM Interface) */}
          {/* This shell is frontend-only. All backend connections must be passed via props. */}

          <Chat
            userId={userId}
            onSendMessage={handleSendMessage}
            onLoadHistory={id => chatService.getUserHistory(id)}
            onClearHistory={id => chatService.clearChatHistory(id)}
          >
            <Button appearance="subtle" icon={<Attach20Regular />} />
            <Button appearance="subtle" icon={<AppGeneric20Regular />} />
          </Chat>

        </Content>

        {/* PANEL RIGHT STACK */}
        {/* These are modular extensions toggled from the header */}
        <PanelRightFirst />
        <PanelRightSecond />
        <PanelRightThird />
        <PanelRightFourth />
      </CoralShellRow>
    </CoralShellColumn>
  );
};

const App: React.FC = () => {
  return (
    <ChatProvider>
      <AppContent />
    </ChatProvider>
  );
};

export default App;