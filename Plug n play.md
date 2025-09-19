# Coral UI Components: Plug n Play Guide

Welcome to `coralUIComponents`, a library of plug-and-play React components for building your custom Coral UI. This guide will walk you through customizing and integrating components in three phases: UI tweaking, mock data population, and backend service integration.

## Getting Started

### Prerequisites
- Node.js (v14 or higher)
- npm or yarn

### Installation
```bash
# Install dependencies
npm install

# Start the development server
npm start
```

### Project Structure Overview
- `src/frontend/App/components/`: Contains all UI components
  - `Layout/`: Core structural components (`CoralShellColumn`, `CoralShellRow`)
  - `Header/`: Header bar components (`Header`, `HeaderTools`, `PanelRightToggles`)
  - `Panels/`: Side panel components (`PanelLeft`, `PanelLeftToolbar`)
  - `Content/`: Main content area components (`Content`, `ContentToolbar`, `Chat`)
  - `eventbus.tsx`: Component communication utility
- `src/frontend/App/services/`: Contains services for backend communication (e.g., `chatService`)

## Customization Phases

### Phase 1: Customizing UI Appearance
Learn how to tailor the look and feel of the components to match your branding and design requirements. This includes changing text, icons, colors, and dimensions.

Detailed instructions for each component group:
- [Customizing the Header](./src/frontend/App/components/Header/README.md)
- [Adjusting Layout Components](./src/frontend/App/components/Layout/README.md)
- [Configuring Panels (Left & Right)](./src/frontend/App/components/Panels/README.md)
- [Styling the Main Content Area](./src/frontend/App/components/Content/README.md)

### Phase 2: Populating Components with Mock Data
Bring your components to life by feeding them with sample data. This step is crucial for testing UIs before connecting to a live backend.

Learn how to:
- Provide list items to `PanelLeft`
- Set initial messages for the `Chat` component in `Content`

Detailed guides:
- [Populating Panels with Data](./src/frontend/App/components/Panels/README.md#phase-2-data-population-mock-data)
- [Adding Mock Data to Content](./src/frontend/App/components/Content/README.md#phase-2-data-population-mock-data)

### Phase 3: Integrating with Services and Backend
Connect your UI to live data and backend logic. Learn how to use existing services or create new ones for full interactivity.

Key areas:
- Understanding and using `chatService`
- Creating new data services: [Working with Services](./src/frontend/App/services/README.md)
- Component communication using `eventbus`: [Using the Event Bus](./src/frontend/App/components/eventbus.README.md)
- Connecting `Chat` to services: [Content Service Integration](./src/frontend/App/components/Content/README.md#phase-3-service-integration--event-handling)

## Advanced Customization
After mastering the basics, you might want to create entirely new components or extend existing ones. The component architecture follows a consistent pattern that you can replicate for your custom elements.

## Troubleshooting & FAQ
- **Q: Components aren't rendering correctly.**  
  A: Check your import paths and ensure all required props are provided.

- **Q: How do I change the theme colors?**  
  A: The components use Fluent UI React components. Refer to the [Fluent UI documentation](https://react.fluentui.dev/) for theming options.

- **Q: Can I use these components outside the Coral shell?**  
  A: Yes, most components can function independently, though some may have dependencies on others. 