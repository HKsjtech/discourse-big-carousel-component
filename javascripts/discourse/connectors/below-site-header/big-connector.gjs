import BigCarousel from "../../components/big-carousel";

<template>
  {{#if (eq settings.plugin_outlet "below-site-header")}}
    <BigCarousel />
  {{/if}}
</template>
