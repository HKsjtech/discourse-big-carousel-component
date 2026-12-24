# big-carousel-rendering Specification

## Purpose

定义 Big Carousel 主题组件对外可观察的渲染与交互契约，包括展示条件、轮播 DOM 结构、slides 数据来源、轮播初始化、用户活动区块及 connector 挂载，确保组件格式迁移前后行为一致。

## Requirements

### Requirement: 展示条件

组件 SHALL 仅在 `shouldDisplay` 为真时渲染轮播，且 `shouldDisplay` SHALL 由设置 `show_on` 决定：`homepage` 时仅首页为真，`top_menu` 时当前路由在 `top_menu` 中为真，`all` 时除 `editCategory`、`admin`、`full-page-search` 路由外为真；其他取值 SHALL 为假。

#### Scenario: 首页模式只在首页展示
- **WHEN** `show_on` 为 `homepage` 且用户位于站点首页
- **THEN** 渲染 `.custom-big-carousel`
- **AND** 用户位于非首页路由时不渲染轮播

#### Scenario: 全部模式下排除管理相关路由
- **WHEN** `show_on` 为 `all` 且当前路由包含 `admin`、`editCategory` 或 `full-page-search`
- **THEN** 不渲染轮播
- **AND** 当前路由为其他页面时渲染轮播

### Requirement: 轮播 DOM 结构

渲染结果 SHALL 包含 `.custom-big-carousel` 根节点、`.custom-big-carousel-slides` 容器、`.custom-big-carousel-prev` 与 `.custom-big-carousel-next` 控制按钮、`.custom-big-carousel-nav` 导航容器，并在加载期间展示 `conditional-loading-spinner`。根节点 SHALL 设置 CSS 变量 `--big-carousel-progress`。

#### Scenario: 渲染轮播骨架
- **WHEN** 组件满足展示条件
- **THEN** 输出上述 class 的 DOM 结构
- **AND** 根节点带有 `--big-carousel-progress` 样式变量

### Requirement: slides 数据来源

组件 SHALL 从设置 `big_carousel_slides` 解析 JSON 数组作为 slides；`slide_type` 为 `slide` 的项作为静态 slides，`slide_type` 为 `user` 的项作为用户 slides。仅当 slides 数量大于 1 时 SHALL 初始化轮播。

#### Scenario: 按 slide_type 分组
- **WHEN** `big_carousel_slides` 包含混合的 `slide` 与 `user` 类型项
- **THEN** 静态 slides 仅含 `slide_type` 为 `slide` 的项
- **AND** 用户 slides 仅含 `slide_type` 为 `user` 的项

#### Scenario: 少于两张不初始化
- **WHEN** slides 总数为 1
- **THEN** 不调用 tiny-slider 初始化

### Requirement: 轮播初始化

当满足展示条件且 slides 大于 1 时，组件 SHALL 加载本地 tiny-slider 资源并以其初始化轮播，容器为 `.custom-big-carousel-slides`，每页 1 项，启用控制按钮、`autoHeight`，并按设置传入 `autoplay`、`autoplayTimeout`、`speed` 及前后按钮与导航容器选择器。启用自动播放时，每次索引变化 SHALL 先暂停再播放以重置进度。

#### Scenario: 初始化轮播
- **WHEN** 满足展示条件且 slides 大于 1
- **THEN** tiny-slider 以 `.custom-big-carousel-slides` 为容器完成初始化
- **AND** 自动播放与速度取自对应设置项

#### Scenario: 自动播放重置进度
- **WHEN** 自动播放启用且轮播索引变化
- **THEN** 轮播先暂停再播放

### Requirement: 用户 slides 数据加载

对每个 `user` 类型 slide，组件 SHALL 请求 `/u/<link>.json` 与 `user_actions.json?offset=0&username=<link>&filter=5`，将用户信息写入 `user_info`，并将最多 3 条活动写入 `user_activity`；全部请求完成后 SHALL 更新用户 slides 列表并结束加载状态。

#### Scenario: 加载用户资料与活动
- **WHEN** slides 中存在 `slide_type` 为 `user` 的项
- **THEN** 发起用户资料与活动请求
- **AND** 每个用户 slide 的 `user_activity` 最多包含 3 条

### Requirement: 用户活动点击跳转

用户活动条目 SHALL 渲染为带 `data-topic-id` 的 `.bc-user-post` 元素，点击时 SHALL 阻止默认行为并跳转到 `/t/<topic_id>`。

#### Scenario: 点击活动条目跳转帖子
- **WHEN** 用户点击某个 `.bc-user-post`
- **THEN** 浏览器跳转到该活动条目对应的 `/t/<topic_id>`

### Requirement: 路由变化时重新初始化

组件 SHALL 监听 `page:changed` 事件并在页面切换后重新执行轮播初始化逻辑；组件销毁时 SHALL 解除该监听。

#### Scenario: 页面切换后刷新轮播
- **WHEN** 用户发生整页路由切换触发 `page:changed`
- **THEN** 组件重新执行展示判断与轮播初始化

#### Scenario: 销毁时清理监听
- **WHEN** 组件被销毁
- **THEN** 不再响应 `page:changed` 事件

### Requirement: connector 挂载点

组件 SHALL 通过两个 connector 挂载：`above-main-container` 与 `below-site-header`；每个 connector SHALL 仅在设置 `plugin_outlet` 等于自身挂载点名称时渲染 Big Carousel。

#### Scenario: 按 plugin_outlet 选择挂载点
- **WHEN** `plugin_outlet` 为 `below-site-header`
- **THEN** 仅 `below-site-header` connector 渲染 Big Carousel
- **AND** `above-main-container` connector 不渲染
