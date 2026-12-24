import { eq } from "truth-helpers";
import BigCarousel from "../../components/big-carousel";

const BelowSiteHeaderConnector = <template>
  {{#if (eq settings.plugin_outlet "below-site-header")}}
    <BigCarousel />
  {{/if}}
</template>;

export default BelowSiteHeaderConnector;
