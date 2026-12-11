# Tasks

## 1. Step 1：connector 迁移到 .gjs

- [x] 1.1 新增 `javascripts/discourse/connectors/above-main-container/big-connector.gjs`，模板保留 `(eq (theme-setting "plugin_outlet") "above-main-container")` 条件并渲染 Big Carousel；验证该文件存在且不再引用 `.hbs`
- [x] 1.2 新增 `javascripts/discourse/connectors/below-site-header/big-connector.gjs`，同样保留 `below-site-header` 条件；验证两个 connector 条件互斥
- [x] 1.3 删除两个 `big-connector.hbs`；验证 `find . -name '*.hbs'` 不再列出 connector，且仓库无对旧 connector 的引用
- [x] 1.4 以单独提交（Step 1）入库；验证 `git log -1` 显示 connector 迁移，且该提交可独立回滚
- [x] 1.5 真机验证：切换设置 `plugin_outlet` 为 `below-site-header` / `above-main-container`，确认组件分别出现在对应挂载点

## 2. Step 2：主组件迁移到 .gjs

- [x] 2.1 新增 `javascripts/discourse/components/big-carousel.gjs`，按设计 D2/D3 将 `ensureSlider` 逻辑原样迁入，用插入 modifier 调用并在 teardown 注销 `page:changed` 与点击监听；验证文件包含全部 slides 过滤、ajax、Promise.all、CSS 变量与 `tns()` 初始化逻辑
- [x] 2.2 在 .gjs 模板中逐字迁移 `templates/components/big-carousel.hbs` 的 DOM 与 class，保留 `shouldDisplay` 条件、`conditional-loading-spinner`、`avatar`、`d-icon`、`html-safe` 表达式；验证所有 CSS class 与迁移前完全一致（逐项比对）
- [x] 2.3 按设计 D4 用 getter 读取路由实现 `shouldDisplay`，移除 `@discourseComputed`；验证 `homepage` / `top_menu` / `all` / 其他取值四个分支结果与 spec 一致
- [x] 2.4 删除 `javascripts/discourse/components/big-carousel.js` 与 `javascripts/discourse/templates/components/big-carousel.hbs`（目录若空则一并删除）；验证 `find . -name '*.hbs'` 无结果
- [x] 2.5 以单独提交（Step 2）入库；验证 `git log -1` 显示主组件迁移，且可独立回滚到 Step 1 状态
- [x] 2.6 真机验证：首页/非首页/管理路由的展示判断、autoplay 与进度条、前后按钮与导航、超过 1 张才初始化、用户活动点击跳转 `/t/<topic_id>`、移动端样式

## 3. 集成验证

- [x] 3.1 完整部署一次，确认管理后台不再出现 `discourse.hbs-extension` 管理员通知；验证通知列表无该项
- [x] 3.2 复查 `discourse.native-array-extensions.filterBy` 通知仍消失，且组件无 JS 控制台报错

## Workflow follow-up

- 部署验证通过后，用 `openspec archive migrate-hbs-to-gjs` 归档变更并同步 spec 到 `openspec/specs/`。
- 归档后校验 `openspec spec list` 中包含 `big-carousel-rendering`。
