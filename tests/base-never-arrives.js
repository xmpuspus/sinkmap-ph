// Loaded by e2e.sh before the page: the base map style never arrives, as on a stalled connection.
const pageFetch = window.fetch;
window.fetch = (url, ...rest) =>
  String(url).includes("openfreemap") ? new Promise(() => {}) : pageFetch(url, ...rest);
