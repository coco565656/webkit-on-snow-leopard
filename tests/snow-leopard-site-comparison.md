# Snow Leopard site comparison, 2026-12-07

Tested browser source revision `60eb26d` on an Intel MacBook running Mac OS X 10.6.8. Compared captures of the initial visible page area with Chrome 158 on another Mac at a 984 × 606 viewport. The test used the same URLs at different times. CodePen was checked in a regular Chrome window. The comparison covers the captured area, without a full-page scroll or interaction test.

| Page | Observation |
| --- | --- |
| Hacker News front page | Header, story numbers, titles and metadata line up. Story order changed between captures. |
| English Wikipedia, WebKit article | Heading, article controls, lead text, infobox and logo are present in both. Text wraps slightly differently. |
| github.com/WebKit/WebKit | Directory names and About panel are visible. Commit summaries and timestamps remain placeholders on the MacBook. An extra curved line crosses the listing. Its console also reports syntax errors parsing private class methods. |
| CodePen, chriscoyier/pen/nBPggM | Three editor columns and preview are visible. The MacBook capture omits the top project/settings bar and bottom toolbar seen in Chrome. |
| three.js, webgl_animation_keyframes | Chrome renders the Littlest Tokyo model. MacBook shows the credit and background only. Basic WebGL 1 and 2 pixel readback pass separately. |
| MDN, webassembly-examples/js-api-examples/index.html | Both show the heading and explanatory text. Font and wrapping differ. |
| WABT, wat2wasm demo | The MacBook compatibility editor converts and saves a basic module, but does not reproduce Chrome's full feature selection, JS editor or log panes. |
| Google search for WebKit and Reddit r/webdev | The MacBook displayed results and posts respectively. Chrome received human-verification pages in headless and regular-window checks. Same-content visual comparison was inconclusive. |
