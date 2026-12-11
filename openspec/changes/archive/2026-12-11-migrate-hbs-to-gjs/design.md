# Design

## Context

- 动机与范围见 proposal.md。
- 当前实现为「经典 Ember 组件 + 外置模板」：`big-carousel.js` 导出 `Component.extend`，模板在 `templates/components/big-carousel.hbs`；另有两个 connector 使用 `theme-setting "plugin_outlet"` 做条件渲染。
- 现有逻辑依赖若干经典 API：`this.set`、`@discourseComputed("router.currentRoute.localName", "router.currentRouteName")`、`didInsertElement` / `willDestroyElement`、`this.element`、`this.appEvents`。
- 运行约束：主题样式与 DOM 结构被 CSS（`common`、`mobile`、`stylesheets`）依赖，class 名必须保持稳定；`assets/tiny-slider.js` 通过 `settings.theme_uploads_local.tiny_slider` 动态加载；行为契约已在 `specs/big-carousel-rendering/spec.md` 固化。

## Goals / Non-Goals

**Goals:**
- 用 `.gjs` 承载主组件与两个 connector，删除全部 `.hbs`。
- 保持 spec 中所有可观察行为不变（DOM、class、设置项、初始化时机、跳转）。
- 通过两个可独立回滚的提交完成迁移（先 connector，后主组件）。

**Non-Goals:**
- 不重写轮播交互或更换 tiny-slider。
- 不改动设置项、数据迁移脚本、样式与资源。
- 不顺手改动与迁移无关的代码风格。

## Decisions

### D1. 组件采用 Glimmer `<template>` 标签式 .gjs，而非保留 hbs
Discourse 将移除 `.hbs`，唯一正解是 `.gjs`。把 JS 与模板合到同一文件，减少跨文件耦合。
- 备选：仅把 connector 改 gjs、主组件保留 hbs —— 不满足通知消除与未来兼容。

### D2. 主组件改为「函数式 Glimmer 组件 + 内部状态类」，而不是硬搬 `Component.extend`
`Component.extend` 与 `this.set` 在路由切换时依赖 Ember 旧式响应链。Glimmer 下更稳妥的是：`<template>` 内通过 `@tracked` 字段驱动渲染，用 `modifier` 或 `@action` 处理生命周期。
- 具体选择：导出一个默认组件（class 或函数组件 + `@tracked`/`@action`），在 `<template>` 中声明 `{{on "click"}}` 与 `{{did-insert}}`（或等价 modifier），把 `didInsertElement` / `willDestroyElement` 的注册/注销迁移到该 modifier。
- 备选：继续 `Component.extend` 并把模板放 js 里的 `layout` —— 仍属经典 API，不符迁移目的。

### D3. `ensureSlider` 拆为「纯初始化方法」+「事件/生命周期绑定」
`ensureSlider` 内部逻辑（过滤 slides、ajax、Promise.all、设置 CSS 变量、`tns()` 初始化）保持原样；仅把调用入口从 `didInsertElement` + `appEvents.on` 改为 Glimmer 的插入 modifier + `page:changed` 订阅。这样可最大限度保持行为一致并便于 review。
- 注意：`tns()` 的 `container` 使用文档级选择器 `.custom-big-carousel-slides`，迁移时保持原选择器以不改变行为；若发现多实例冲突再另开变更（不在本变更范围）。

### D4. `shouldDisplay` 由 getter + `@tracked` 或服务读取实现
模板需要响应 `router.currentRoute.localName` 与 `router.currentRouteName`。Glimmer 下用 getter 读取路由服务，或在路由变化事件中 `@tracked` 刷新 `shouldDisplay` 值；选择能保证 `page:changed` 后重新求值。
- 备选：保留 `discourseComputed` —— 它属于旧装饰器路径，跨版本风险更高。

### D5. connector 用 `.gjs` 包裹大横幅组件
两个 connector 改为 `.gjs`：模板内保留 `(eq (theme-setting "plugin_outlet") "<outlet>")` 条件并渲染 `<BigCarousel />`（或等价的组件引用）。connector 路径仍位于 `connectors/<outlet>/<name>.gjs`，符合 Discourse connector 约定。

### D6. 分两步提交
- Step 1：connector 迁移（低风险，独立可回滚）。
- Step 2：主组件迁移（高风险的响应式与生命周期改造）。
两步各自可单独回滚，且 Step 1 完成后组件仍可工作（connector 渲染的是同名组件的 gjs 版本）。

## Risks / Trade-offs

- [Glimmer 生命周期时机不同，`tns()` 可能拿到未就绪的 DOM] → 在插入 modifier 中执行，保留 `this.element.querySelector` 的回退逻辑；真机验证。
- [`page:changed` 在 glimmer 下可能重复触发导致重复初始化] → 初始化前做防护（例如记录当前已初始化的根节点），并在真机验证路由切换。
- [销毁时事件与监听清理不完整] → 在 modifier 的 teardown 中注销 `page:changed` 与点击监听，与现有 `willDestroyElement` 行为对齐。
- [connector 迁移后可能不被识别] → 先在 Step 1 单独部署验证 connector 能渲染组件，再进入 Step 2。
- [CSS 依赖 class 名] → 模板逐字保留所有 class 与内联样式表达式。

## Migration Plan

1. Step 1 提交：新增两个 `big-connector.gjs`，删除两个 `.hbs`；部署验证挂载点切换正常。
2. Step 2 提交：新增 `big-carousel.gjs`，删除 `big-carousel.js` 与 `templates/components/big-carousel.hbs`；部署验证轮播、自动播放、进度条、导航、用户活动点击、移动端样式。
3. 回滚：任一步出问题可单独 `git revert` 对应提交；Step 1 回滚后恢复 hbs connector。

## Open Questions

- 无必须在编码前解决、且会改变 spec 或任务拆分的问题；真机验证发现的具体问题作为后续变更处理。
