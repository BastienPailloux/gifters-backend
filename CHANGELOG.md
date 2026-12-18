# Changelog

## [1.1.0](https://github.com/BastienPailloux/gifters-backend/compare/v1.0.0...v1.1.0) (2026-12-16)

### Features

* add a route to cancel a purchase ([#152](https://github.com/BastienPailloux/gifters-backend/issues/152)) ([23a6d5b](https://github.com/BastienPailloux/gifters-backend/commit/23a6d5b6933eb1c0419c9732f4cc01822784bfd7))

### Bug Fixes

* a recipient can never see a gift intended for them, even as its creator ([#156](https://github.com/BastienPailloux/gifters-backend/issues/156))
* accepting an invitation for a group you already belong to returns an error ([#156](https://github.com/BastienPailloux/gifters-backend/issues/156))
* a parent can buy a gift whose recipient is one of their children ([#156](https://github.com/BastienPailloux/gifters-backend/issues/156))
* align GiftIdea.visible_to_user scope with visible_to? ([#161](https://github.com/BastienPailloux/gifters-backend/issues/161)) ([a363d2c](https://github.com/BastienPailloux/gifters-backend/commit/a363d2c7262adbc1277d8d9e9956995313f61fb1))
* change the sender for fr ([#148](https://github.com/BastienPailloux/gifters-backend/issues/148)) ([b44c198](https://github.com/BastienPailloux/gifters-backend/commit/b44c198c3ba7323ff7c4ed6644aac8593a19692c))

### Maintenance

* update gems, Rails 8.1, Ruby 3.4.13 and fix security alerts ([#158](https://github.com/BastienPailloux/gifters-backend/issues/158))
* blocking CI, automated releases and Scalingo deploy; migrations run on deploy ([#160](https://github.com/BastienPailloux/gifters-backend/issues/160))
