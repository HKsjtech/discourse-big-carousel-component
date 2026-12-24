/* global tns */
import Component from "@glimmer/component";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { next } from "@ember/runloop";
import { tracked } from "@glimmer/tracking";
import { trustHTML } from "@ember/template";
import { and, or } from "truth-helpers";
import didInsert from "@ember/render-modifiers/modifiers/did-insert";
import willDestroy from "@ember/render-modifiers/modifiers/will-destroy";
import { getOwner } from "@ember/application";
import loadScript from "discourse/lib/load-script";
import { ajax } from "discourse/lib/ajax";
import { defaultHomepage } from "discourse/lib/utilities";
import ConditionalLoadingSpinner from "discourse/components/conditional-loading-spinner";
import avatar from "discourse/helpers/avatar";
import dIcon from "discourse/helpers/d-icon";

const PROGRESS_MS = 5000;

export default class BigCarousel extends Component {
  @service router;
  @service siteSettings;

  @tracked isLoading = true;
  @tracked bigStaticSlides = [];
  @tracked bigUserSlides = [];

  element = null;

  get appEvents() {
    return getOwner(this).lookup("service:app-events");
  }

  bgColorStyle(slide) {
    return `background-color:${slide.slide_bg_color};`;
  }

  backgroundStyle(slide) {
    return `background:${slide.text_bg};`;
  }

  get bigSlides() {
    return JSON.parse(settings.big_carousel_slides);
  }

  get shouldDisplay() {
    const currentRouterLocalName = this.router.currentRoute?.localName;
    const currentRouteName = this.router.currentRouteName;

    switch (settings.show_on) {
      case "homepage":
        return currentRouteName === `discovery.${defaultHomepage()}`;
      case "top_menu": {
        const topMenuRoutes = this.siteSettings.top_menu
          .split("|")
          .filter(Boolean);
        return topMenuRoutes.includes(currentRouterLocalName);
      }
      case "all":
        return !/editCategory|admin|full-page-search/.test(currentRouteName);
    }

    return false;
  }

  @action
  setupSlider(element) {
    this.element = element;
    this._handlePageChanged = () => this.ensureSlider();
    this.appEvents.on("page:changed", this, this._handlePageChanged);

    // Handle user activity post click
    this._handleClick = (e) => {
      const postElement = e.target.closest(".bc-user-post");
      if (postElement) {
        e.preventDefault();
        const topicId = postElement.dataset.topicId;
        if (topicId) {
          window.location.href = `/t/${topicId}`;
        }
      }
    };
    element.addEventListener("click", this._handleClick);

    this.ensureSlider();
  }

  @action
  teardownSlider() {
    if (this._handlePageChanged) {
      this.appEvents.off("page:changed", this, this._handlePageChanged);
      this._handlePageChanged = null;
    }

    if (this.element && this._handleClick) {
      this.element.removeEventListener("click", this._handleClick);
    }

    if (this._slider) {
      this._slider.destroy();
      this._slider = null;
    }
    this._imageRefreshHandler = null;

    this._handleClick = null;
    this.element = null;
  }

  ensureSlider() {
    if (!this.element || !this.shouldDisplay || this.bigSlides.length <= 1) {
      return;
    }

    // Avoid stacking tiny-slider instances on repeated `page:changed` events
    // while the previous initialization is still in flight.
    if (this._initializing) {
      return;
    }
    this._initializing = true;

    // set up static populated slides
    const bigStaticSlides = this.bigSlides.filter(
      (slide) => slide.slide_type === "slide"
    );
    const staticSlides = Promise.all(bigStaticSlides);

    let bigUserSlides = [];

    // get user info
    const userSlides = this.bigSlides.filter(
      (slide) => slide.slide_type === "user"
    );
    let userSetup = Promise.all(
      userSlides.map((slide) => {
        return ajax(`/u/${slide.link}.json`).then((result) => {
          slide.user_info = result;
        });
      })
    );

    // get user activity
    let userActivity = Promise.all(
      userSlides.map((slide) => {
        return ajax(
          `user_actions.json?offset=0&username=${slide.link}&filter=5`
        ).then((result) => {
          slide.user_activity = result.user_actions.slice(0, 3);
          bigUserSlides.push(slide);
        });
      })
    );

    Promise.all([staticSlides, userSetup, userActivity])
      .then(() => {
        this.bigUserSlides = bigUserSlides;
        this.bigStaticSlides = bigStaticSlides;

        return loadScript(settings.theme_uploads_local.tiny_slider);
      })
      .then(
        () =>
          // Wait until the newly tracked slides have been rendered into the DOM
          // before tiny-slider measures/initialises, otherwise it sees an empty
          // container and leaves every slide stacked vertically.
          new Promise((resolve) => next(resolve))
      )
      .then(() => this._waitForImages())
      .then(async () => {
        const root =
          this.element?.querySelector?.(".custom-big-carousel") || this.element;
        if (!root) {
          return;
        }

        root.style.setProperty("--big-carousel-progress", `${PROGRESS_MS}ms`);

        const container = root.querySelector(".custom-big-carousel-slides");
        if (!container) {
          return;
        }

        // Don't initialise until there is something to slide.
        const slideCount = await this._waitForSlides(container);
        if (slideCount <= 1) {
          return;
        }

        const slider = tns({
          container,
          items: 1,
          controls: true,
          autoHeight: true,
          autoplay: settings.big_carousel_autoplay,
          autoplayTimeout: PROGRESS_MS,
          speed: settings.big_carousel_speed,
          prevButton: root.querySelector(".custom-big-carousel-prev"),
          nextButton: root.querySelector(".custom-big-carousel-next"),
          navContainer: root.querySelector(".custom-big-carousel-nav"),
        });

        this._slider = slider;

        // Images may still be loading; recompute the autoHeight of each slide
        // once they are ready so shorter slides aren't misaligned.
        this._imageRefreshHandler = () => slider.refresh();
        root.querySelectorAll(".custom-big-carousel-image").forEach((img) => {
          if (img.complete) {
            return;
          }
          img.addEventListener("load", this._imageRefreshHandler, {
            once: true,
          });
        });

        if (settings.big_carousel_autoplay && slider?.events) {
          slider.events.on("indexChanged", () => {
            slider.pause();
            slider.play();
          });
        }
      })
      .finally(() => {
        this._initializing = false;
        this.isLoading = false;
      });
  }

  _waitForSlides(container) {
    return new Promise((resolve) => {
      let attempts = 0;
      const check = () => {
        const count = container.querySelectorAll(
          ".custom-big-carousel-slide"
        ).length;
        if (count > 1 || attempts >= 30) {
          resolve(count);
          return;
        }
        attempts++;
        next(() => setTimeout(check, 30));
      };
      check();
    });
  }

  _waitForImages() {
    if (!this.element) {
      return Promise.resolve();
    }

    const images = [
      ...this.element.querySelectorAll(".custom-big-carousel-image"),
    ].filter((img) => !img.complete);

    if (images.length === 0) {
      return Promise.resolve();
    }

    return Promise.all(
      images.map(
        (img) =>
          new Promise((resolve) => {
            const done = () => {
              img.removeEventListener("load", done);
              img.removeEventListener("error", done);
              resolve();
            };
            img.addEventListener("load", done);
            img.addEventListener("error", done);
          })
      )
    );
  }

  <template>
    {{#if this.shouldDisplay}}
      <div
        class="custom-big-carousel"
        {{didInsert this.setupSlider}}
        {{willDestroy this.teardownSlider}}
      >
        <div class="custom-big-carousel-slides">
          {{#each this.bigStaticSlides as |bs|}}
            <a
              href={{bs.link}}
              class="custom-big-carousel-slide {{if (or bs.image_url bs.mobile_image_url) "has-image"}}"
              style={{trustHTML (this.bgColorStyle bs)}}
            >
              {{#if bs.image_url}}
                <img
                  class="custom-big-carousel-image{{if bs.mobile_image_url " is-desktop"}}"
                  src={{bs.image_url}}
                  alt={{bs.headline}}
                />
              {{/if}}
              {{#if bs.mobile_image_url}}
                <img
                  class="custom-big-carousel-image{{if bs.image_url " is-mobile"}}"
                  src={{bs.mobile_image_url}}
                  alt={{bs.headline}}
                />
              {{/if}}
              <div class="custom-big-carousel-content">
                <div class="custom-big-carousel-outer-wrap wrap">
                  <div
                    class="custom-big-carousel-inner-wrap"
                    style={{trustHTML (this.backgroundStyle bs)}}
                  >
                    <div class="custom-big-carousel-main-content">
                      <h2>
                        {{bs.headline}}
                      </h2>

                      <p>
                        {{bs.text}}
                      </p>

                      {{#if (and bs.button_text bs.link)}}
                        <a href={{bs.link}} class="btn btn-primary btn-text">
                          {{bs.button_text}}
                        </a>
                      {{/if}}
                    </div>
                  </div>
                </div>
              </div>
            </a>
          {{/each}}

          {{#each this.bigUserSlides as |bs|}}
            <a
              href="/u/{{bs.link}}"
              class="custom-big-carousel-slide user-slide {{if (or bs.image_url bs.mobile_image_url) "has-image"}}"
              style={{trustHTML (this.bgColorStyle bs)}}
            >
              {{#if bs.image_url}}
                <img
                  class="custom-big-carousel-image{{if bs.mobile_image_url " is-desktop"}}"
                  src={{bs.image_url}}
                  alt={{bs.headline}}
                />
              {{/if}}
              {{#if bs.mobile_image_url}}
                <img
                  class="custom-big-carousel-image{{if bs.image_url " is-mobile"}}"
                  src={{bs.mobile_image_url}}
                  alt={{bs.headline}}
                />
              {{/if}}
              <div class="custom-big-carousel-content">
                <div class="custom-big-carousel-outer-wrap wrap">
                  <div class="custom-big-carousel-inner-wrap">
                    <div class="custom-big-carousel-main-content">
                      <h4>
                        {{bs.headline}}
                      </h4>
                      <div style={{trustHTML (this.backgroundStyle bs)}}>
                        <h3>
                          <span>
                            {{avatar bs.user_info.user imageSize="huge"}}
                            {{bs.user_info.user.username}}
                          </span>
                        </h3>
                      </div>

                      <p class="bs-main-text">
                        {{bs.text}}
                      </p>
                    </div>

                    {{#if bs.user_activity}}
                      <div class="bc-user-activity">
                        <h4>Recent Activity</h4>

                        {{#each bs.user_activity as |activity|}}
                          <div
                            class="bc-user-post"
                            data-topic-id={{activity.topic_id}}
                          >
                            <div class="bc-user-post-title">
                              {{activity.title}}
                            </div>
                            <p class="bc-user-post-excerpt">
                              {{trustHTML activity.excerpt}}
                            </p>
                          </div>
                        {{/each}}
                      </div>
                    {{/if}}
                  </div>
                </div>
              </div>
            </a>
          {{/each}}
        </div>

        <div class="custom-big-carousel-controls">
          <div class="custom-big-carousel-prev">
            {{dIcon "chevron-left"}}
          </div>

          <div class="custom-big-carousel-nav">
            {{#each this.bigStaticSlides}}
              <div class="custom-big-carousel-nav-item"></div>
            {{/each}}

            {{#each this.bigUserSlides}}
              <div class="custom-big-carousel-nav-item"></div>
            {{/each}}
          </div>

          <div class="custom-big-carousel-next">
            {{dIcon "chevron-right"}}
          </div>
        </div>

        <ConditionalLoadingSpinner @condition={{this.isLoading}} />
      </div>
    {{/if}}
  </template>
}
