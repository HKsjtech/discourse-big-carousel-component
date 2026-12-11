# Proposal

## Why

Discourse 自 2026-03 起弃用主题与插件中的 `.hbs` 文件，并计划在 `2026.8.0-latest` 周期移除支持，管理后台会对仍使用 `.hbs` 的主题展示 `discourse.hbs-extension` 管理员通知。本组件目前有 3 个 `.hbs` 文件（主组件模板 + 2 个 connector），属于该通知范围；在 `.hbs` 支持被移除前必须迁移到 `.gjs` 格式，否则组件将无法加载。

## What Changes

- 将 `javascripts/discourse/connectors/above-main-container/big-connector.hbs` 与 `javascripts/discourse/connectors/below-site-header/big-connector.hbs` 迁移为对应的 `.gjs` connector 组件（**BREAKING**：旧 `.hbs` 文件删除）。
- 将 `javascripts/discourse/components/big-carousel.js` + `javascripts/discourse/templates/components/big-carousel.hbs` 合并迁移为单个 `javascripts/discourse/components/big-carousel.gjs`（**BREAKING**：经典 `@ember/component` 改为 Glimmer 组件，旧 `.js` 与 `.hbs` 删除）。
- 保留对外可见行为：轮播 DOM 结构、CSS class、`--big-carousel-progress` 变量、tiny-slider 初始化参数、用户活动点击跳转、`show_on` / `plugin_outlet` / slides 设置项语义。
- 保留 `ensureSlider` 在初始渲染与 `page:changed` 时的执行时机（改为 Glimmer 可用的实现方式）。
- 迁移完成后组件不再产生 `discourse.hbs-extension` 管理员通知。

## Capabilities

### New Capabilities

- `big-carousel-rendering`: 描述 Big Carousel 组件的渲染契约——何时展示、轮播 DOM 结构、静态/用户 slides 数据来源、轮播初始化、用户活动区块与点击跳转，以及 connector 挂载点选择。用于锁定迁移前后必须保持一致的行为。

### Modified Capabilities

（无。项目此前没有 spec；本次为行为不变的载体迁移，契约以新增 capability 形式固化。）

## Impact

- 代码：
  - 删除 `javascripts/discourse/components/big-carousel.js`
  - 删除 `javascripts/discourse/templates/components/big-carousel.hbs`
  - 删除 2 个 `connectors/*/big-connector.hbs`
  - 新增 `javascripts/discourse/components/big-carousel.gjs`
  - 新增 2 个 `connectors/*/big-connector.gjs`
- 依赖：`@ember/component`、`discourseComputed`、`this.set` 等经典 API 使用方式随之移除；`loadScript`、`ajax`、`avatar`、`d-icon`、`conditional-loading-spinner`、`theme-setting` 仍使用。
- 设置/数据：`settings.big_carousel_slides`、`big_carousel_autoplay`、`big_carousel_speed`、`show_on`、`plugin_outlet` 语义不变；`migrations/settings/0001-add-mobile-image-url.js` 不受影响。
- 运行环境：需要支持 Glimmer 模板标签（`.gjs`）的 Discourse 版本；`assets/tiny-slider.js` 的本地上传资源加载方式不变。
- 风险：Glimmer 下生命周期与 `page:changed` 时机、`this.element` 获取方式变化，需在真机（含移动端）验证轮播、自动播放、进度条、导航与用户活动点击。
