/**
 * router.js - Client-side URL routing for SayWhere
 *
 * Handles path-based and hash-based navigation for sharing locations.
 */

export class Router {
  constructor() {
    this.routeCallbacks = [];
    this.currentRoute = null;
    this.isNavigating = false; // Flag to prevent recursive route changes
  }

  /**
   * Initialize router and listen for navigation events
   */
  init() {
    // Listen for popstate (back/forward buttons)
    window.addEventListener('popstate', () => {
      this.handleRouteChange();
    });

    // Parse initial route
    this.handleRouteChange();

    return this;
  }

  /**
   * Parse current URL and trigger callbacks
   */
  handleRouteChange() {
    // Prevent recursive route changes
    if (this.isNavigating) {
      return;
    }

    const route = this.parseCurrentUrl();
    this.currentRoute = route;

    // Notify all listeners
    this.routeCallbacks.forEach(callback => {
      callback(route);
    });
  }

  /**
   * Parse URL to extract route information
   * @returns {Object} Route object
   */
  parseCurrentUrl() {
    const path = window.location.pathname;
    const hash = window.location.hash;
    const params = new URLSearchParams(window.location.search);

    // Check for hash-based routing first (fallback)
    if (hash.startsWith('#/')) {
      return this.parseHashRoute(hash, params);
    }

    // Parse path-based routing
    return this.parsePathRoute(path, params);
  }

  /**
   * Parse path-based route
   * @param {string} path - URL pathname
   * @param {URLSearchParams} params - Query parameters
   * @returns {Object} Route
   */
  parsePathRoute(path, params) {
    // Remove leading slash
    const cleanPath = path.replace(/^\/+/, '');

    // Home page
    if (!cleanPath || cleanPath === 'index.html') {
      return {
        type: 'home',
        phrase: null,
        coords: null,
        altitude: this.parseAltitude(params)
      };
    }

    // Coordinate mode (hash-based only)
    if (params.has('coords')) {
      const coords = params.get('coords').split(',');
      if (coords.length === 2) {
        return {
          type: 'coords',
          coords: {
            lat: parseFloat(coords[0]),
            lon: parseFloat(coords[1])
          },
          precision: parseInt(params.get('p')) || 5,
          altitude: this.parseAltitude(params)
        };
      }
    }

    // Phrase mode (path segments as words)
    const words = cleanPath.split('/').filter(w => w.length > 0);
    if (words.length >= 1 && words.length <= 6) {
      // Validate words (basic check)
      const validWords = words.every(w => /^[a-z]+$/i.test(w));
      if (validWords) {
        return {
          type: 'phrase',
          phrase: words.join('.').toLowerCase(),
          altitude: this.parseAltitude(params)
        };
      }
    }

    // Unknown/invalid route
    return {
      type: 'home',
      phrase: null,
      coords: null,
      altitude: null
    };
  }

  /**
   * Parse hash-based route (fallback)
   * @param {string} hash - URL hash
   * @param {URLSearchParams} params - Query parameters
   * @returns {Object} Route
   */
  parseHashRoute(hash, params) {
    const hashPath = hash.substring(2); // Remove '#/'

    // Coordinate mode
    if (params.has('coords')) {
      const coords = params.get('coords').split(',');
      if (coords.length === 2) {
        return {
          type: 'coords',
          coords: {
            lat: parseFloat(coords[0]),
            lon: parseFloat(coords[1])
          },
          precision: parseInt(params.get('p')) || 5,
          altitude: this.parseAltitude(params)
        };
      }
    }

    // Phrase mode
    if (hashPath) {
      const words = hashPath.split('/').filter(w => w.length > 0);
      if (words.length >= 1 && words.length <= 6) {
        return {
          type: 'phrase',
          phrase: words.join('.').toLowerCase(),
          altitude: this.parseAltitude(params)
        };
      }
    }

    return {
      type: 'home',
      phrase: null,
      coords: null,
      altitude: null
    };
  }

  /**
   * Parse altitude from query parameters
   * @param {URLSearchParams} params
   * @returns {number|null}
   */
  parseAltitude(params) {
    if (params.has('alt')) {
      const alt = parseFloat(params.get('alt'));
      return isNaN(alt) ? null : alt;
    }
    return null;
  }

  /**
   * Navigate to phrase (update URL)
   * @param {string} phrase - SayWhere phrase
   * @param {number|null} altitude - Optional altitude
   * @param {boolean} replaceState - Use replaceState instead of pushState
   */
  navigateToPhrase(phrase, altitude = null, replaceState = false) {
    const words = phrase.split('.');
    const path = `/${words.join('/')}`;

    // Add altitude parameter if present
    const url = altitude !== null && altitude !== 0
      ? `${path}?alt=${altitude}`
      : path;

    // Set flag to prevent triggering callbacks
    this.isNavigating = true;

    if (replaceState) {
      window.history.replaceState({}, '', url);
    } else {
      window.history.pushState({}, '', url);
    }

    // Update current route but don't trigger callbacks
    this.currentRoute = this.parseCurrentUrl();

    // Reset flag
    this.isNavigating = false;
  }

  /**
   * Navigate to coordinates (encode mode)
   * @param {number} lat - Latitude
   * @param {number} lon - Longitude
   * @param {number} precision - Word count
   * @param {number|null} altitude - Optional altitude
   * @param {boolean} replaceState - Use replaceState instead of pushState
   */
  navigateToCoords(lat, lon, precision = 5, altitude = null, replaceState = false) {
    let url = `/?coords=${lat},${lon}&p=${precision}`;

    if (altitude !== null && altitude !== 0) {
      url += `&alt=${altitude}`;
    }

    // Set flag to prevent triggering callbacks
    this.isNavigating = true;

    if (replaceState) {
      window.history.replaceState({}, '', url);
    } else {
      window.history.pushState({}, '', url);
    }

    // Update current route but don't trigger callbacks
    this.currentRoute = this.parseCurrentUrl();

    // Reset flag
    this.isNavigating = false;
  }

  /**
   * Navigate to home
   * @param {boolean} replaceState - Use replaceState instead of pushState
   */
  navigateToHome(replaceState = false) {
    // Set flag to prevent triggering callbacks
    this.isNavigating = true;

    if (replaceState) {
      window.history.replaceState({}, '', '/');
    } else {
      window.history.pushState({}, '', '/');
    }

    // Update current route but don't trigger callbacks
    this.currentRoute = this.parseCurrentUrl();

    // Reset flag
    this.isNavigating = false;
  }

  /**
   * Register callback for route changes
   * @param {Function} callback - Callback function (route) => void
   */
  onRouteChange(callback) {
    this.routeCallbacks.push(callback);
  }

  /**
   * Get current route
   * @returns {Object} Current route
   */
  getCurrentRoute() {
    return this.currentRoute;
  }
}
