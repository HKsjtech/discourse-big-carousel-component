import { eq } from "truth-helpers";
import BigCarousel from "../../components/big-carousel";

const AboveMainContainerConnector = <template>
  {{#if (eq settings.plugin_outlet "above-main-container")}}
    <BigCarousel />
  {{/if}}
</template>;

export default AboveMainContainerConnector;
