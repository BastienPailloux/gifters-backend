# Changelog

## [1.1.0](https://github.com/BastienPailloux/gifters-backend/compare/v1.0.0...v1.1.0) (2026-12-16)


### Features

* add a route to cancel a purchase ([#152](https://github.com/BastienPailloux/gifters-backend/issues/152)) ([23a6d5b](https://github.com/BastienPailloux/gifters-backend/commit/23a6d5b6933eb1c0419c9732f4cc01822784bfd7))
* add CreateGroupTool MCP tool ([29963f3](https://github.com/BastienPailloux/gifters-backend/commit/29963f3d134cb8c99be019ec7ccf25f2046f0bf1))
* add CreateInvitationTool MCP tool ([7e00608](https://github.com/BastienPailloux/gifters-backend/commit/7e00608f84ba6d03c52becaebe04280d0d87ebc8))
* add DeleteGroupTool MCP tool ([fdc6444](https://github.com/BastienPailloux/gifters-backend/commit/fdc64447095e93dabf303a25a25a471407cec49f))
* add GetGroupTool MCP tool ([dff29f9](https://github.com/BastienPailloux/gifters-backend/commit/dff29f920bfbab1e653bc94f279bcbca7bd9a445))
* add GroupSerializer ([1df4606](https://github.com/BastienPailloux/gifters-backend/commit/1df460657fb39299daaad96048479232b8b26b26))
* add InvitationSerializer ([12b2d66](https://github.com/BastienPailloux/gifters-backend/commit/12b2d66a553f29fb487e745e4418eada7ab89a57))
* add pgvector extension and embedding column to gift_ideas ([bf6792a](https://github.com/BastienPailloux/gifters-backend/commit/bf6792af27a1f20cfb276e917bafbbc42ca74911))
* add RemoveMemberTool MCP tool ([994ec2e](https://github.com/BastienPailloux/gifters-backend/commit/994ec2e2331541a4e4f805c33b035e4114e40bf4))
* add UpdateGroupTool MCP tool ([aaec19e](https://github.com/BastienPailloux/gifters-backend/commit/aaec19eb2d7b3fc6bda00f003e12e010f3e6fc03))
* **mcp:** create mcp server ([#155](https://github.com/BastienPailloux/gifters-backend/issues/155)) ([7a5a458](https://github.com/BastienPailloux/gifters-backend/commit/7a5a45845e5c7c081e383b2f2601653b81ee37a8))
* **mcp:** create user tools ([#157](https://github.com/BastienPailloux/gifters-backend/issues/157)) ([6fed7d3](https://github.com/BastienPailloux/gifters-backend/commit/6fed7d3caf83c81d9e26e0d10894946023be9eb0))
* **mcp:** gift ideas tools ([#156](https://github.com/BastienPailloux/gifters-backend/issues/156)) ([26af83d](https://github.com/BastienPailloux/gifters-backend/commit/26af83d5fa39c653158e3a27681fd2e60b5448f9))
* move ListGroupsTool to Tools::Groups namespace ([5fbacbc](https://github.com/BastienPailloux/gifters-backend/commit/5fbacbcbd832dcaa61a6fcd1ec29cad1129294a7))
* register Group/Invitation/Membership MCP tools in McpController ([7055b1e](https://github.com/BastienPailloux/gifters-backend/commit/7055b1e04ca0843f9cafe8353407a960f0ea20e8))


### Bug Fixes

* align GiftIdea.visible_to_user scope with visible_to? ([#161](https://github.com/BastienPailloux/gifters-backend/issues/161)) ([a363d2c](https://github.com/BastienPailloux/gifters-backend/commit/a363d2c7262adbc1277d8d9e9956995313f61fb1))
* avoid N+1 in GroupSerializer#serialize_full, tighten member spec ([1494f47](https://github.com/BastienPailloux/gifters-backend/commit/1494f47afeddcc788394103bd5dfc298dc2e54bd))
* change the sender for fr ([#148](https://github.com/BastienPailloux/gifters-backend/issues/148)) ([b44c198](https://github.com/BastienPailloux/gifters-backend/commit/b44c198c3ba7323ff7c4ed6644aac8593a19692c))
* remove dead methods, add authorize! specs for write tools ([e85002f](https://github.com/BastienPailloux/gifters-backend/commit/e85002fba2370fe5ef91a676888f9e8b504db4ad))
* scope group lookup in ListGroupMembersTool#call for defense-in-depth ([f21b9d7](https://github.com/BastienPailloux/gifters-backend/commit/f21b9d730e95d236c3a599d7fc3c4bb80d83c5d1))
* update stale ListGroupsTool references to Tools::Groups namespace ([f01682a](https://github.com/BastienPailloux/gifters-backend/commit/f01682a4fce3ea52ad4e5063c739fc9cdfae40db))
* use empty string instead of nil for current_user_role in error responses ([ff8448e](https://github.com/BastienPailloux/gifters-backend/commit/ff8448ee22301c41976041e4e082eb4eca7f7d49))
* use eq assertion for invitation_url in InvitationSerializer spec ([72ac2e9](https://github.com/BastienPailloux/gifters-backend/commit/72ac2e9e3b1a8316aea8de72e47a826522769920))
* use JSON::ParserError, fix error code, add McpController spec ([bfcdfdc](https://github.com/BastienPailloux/gifters-backend/commit/bfcdfdcfdb2964ce78b05f82d0e137cdba8e275f))
