import React from "react";
import PanelRight from "./components/Panels/PanelRight.js";
import { Button } from "@fluentui/react-components";
import { History20Filled, MoreHorizontalRegular } from "@fluentui/react-icons";
import PanelRightToolbar from "./components/Panels/PanelRightToolbar.js";
import ChatHistory from "./components/ChatHistory/ChatHistory";

const PanelRightFirst: React.FC = () => {
  return (
    <div>
      <PanelRight 
      panelWidth={450} // Defines entry width for right panel. Only needed on first panel.
      defaultClosed={false} // Changed to false to show chat history by default
      panelResize={true} // Defines if the panel can be resized or not
      panelType="first" // Connected to PanelRightToggles in the header.

      >
        <PanelRightToolbar
        panelTitle="Chat History"
        panelIcon={<History20Filled />}>
          <Button appearance="subtle" icon={<MoreHorizontalRegular />} />
        </PanelRightToolbar>
        <div style={{ padding: "0 16px 16px 16px", height: "calc(100% - 60px)" }}>
          <ChatHistory />
        </div>
      </PanelRight>
    </div>
  );
};

export default PanelRightFirst;
