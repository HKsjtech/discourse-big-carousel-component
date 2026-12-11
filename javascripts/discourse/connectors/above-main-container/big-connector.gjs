import BigCarousel from "../../components/big-carousel";

<template>
  {{#if (eq settings.plugin_outlet "above-main-container")}}
    <BigCarousel />
  {{/if}}
</template>
