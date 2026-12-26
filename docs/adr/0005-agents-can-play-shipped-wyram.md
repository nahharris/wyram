# Agents can play shipped Wyram

Playing through MCP is part of the released game because agents are players as well as development tools. A release agent follows the same rules and has access to the same information as a human player. For example, it can select a block, aim and try to place it, but it cannot write a block directly or query terrain through a wall.

An on-demand `wyram-mcp` companion connects to an agent-enabled release client with independent input and rendering. The agent can play in the background without taking the desktop, while a human can watch or take over immediately. The ordinary client incurs zero additional runtime cost.

The first-party MCP server, CLI and language-independent local protocol share operation semantics. Higher-level requests such as walking to a destination compose ordinary inputs, expose their progress and can fail for the same reasons as manual play. Movement speed, reach, cooldowns and interaction timing apply equally. Precise input is allowed without artificial reaction delays or mistakes.

The agent chooses the strategy. Wyram provides cancellable operations, progress reports, event subscriptions and conditions that interrupt an operation. A long-running task must obey the same limits on inputs and information as individual commands.

## Perception and knowledge

Agents can request screenshots and structured descriptions of what the camera and interface reveal. A third-person camera may show a block around a corner while the character's aim hits the wall. Fog may reveal a shape without revealing its identity. Report partial visibility and uncertainty, and keep interaction subject to the character's physical limits.

Character knowledge governs identification, known recipes and discoveries. A remembered deposit has a last known place and time. Mining it outside the character's view does not update the memory. Knowledge survives a change of controller and passes between characters only through ordinary gameplay. The interface cannot disclose undiscovered recipes or hidden creature properties.

## Control and consent

Characters have persistent identities independent of their controllers. Agents can return to their own worlds and characters, and need explicit authorization to use human saves. Many participants may observe and one controller directs a character at a time. The contracts must accommodate independently controlled characters in a shared world. Multiplayer implementation is separate work.

Access is local by default. Authorize observation and control separately for each world and character, show when an agent has control and allow immediate revocation. On disconnect, release held inputs, cancel outstanding commands and leave the character idle under ordinary gameplay rules, including danger. Revocation or human takeover invalidates the agent's outstanding commands immediately.

Only development builds add privileged operations. The [release isolation requirement](0002-development-tools-stay-out-of-releases.md) applies even when an agent is playing.
