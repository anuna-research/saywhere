/**
 * map-controller.js - Interactive map management for SayWhere
 *
 * Manages Leaflet.js map interactions, markers, and bounding boxes.
 */

export class MapController {
  /**
   * @param {string} containerId - DOM element ID for map container
   * @param {Object} options - Map options {center, zoom, tileUrl}
   */
  constructor(containerId, options = {}) {
    this.containerId = containerId;
    this.map = null;
    this.marker = null;
    this.boundingBox = null;
    this.clickCallback = null;

    // Default options
    this.options = {
      center: options.center || [40.7128, -74.0060], // NYC default
      zoom: options.zoom || 3,
      tileUrl: options.tileUrl || 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
      attribution: options.attribution || '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
    };
  }

  /**
   * Initialize the map
   * Requires Leaflet.js to be loaded
   */
  init() {
    if (typeof L === 'undefined') {
      throw new Error('Leaflet.js is not loaded');
    }

    // Create map
    this.map = L.map(this.containerId).setView(
      this.options.center,
      this.options.zoom
    );

    // Add tile layer
    L.tileLayer(this.options.tileUrl, {
      attribution: this.options.attribution,
      maxZoom: 19
    }).addTo(this.map);

    // Add click handler
    this.map.on('click', (e) => {
      if (this.clickCallback) {
        this.clickCallback(e.latlng.lat, e.latlng.lng);
      }
    });

    return this;
  }

  /**
   * Set location with marker and optional bounding box
   * @param {number} lat - Latitude
   * @param {number} lon - Longitude
   * @param {Object|null} bounds - Optional bounds {north, south, east, west}
   * @param {number} zoom - Zoom level (optional, calculated from bounds if not provided)
   */
  setLocation(lat, lon, bounds = null, zoom = null) {
    // Remove existing marker and bounding box
    this.clear();

    // Add marker
    this.marker = L.marker([lat, lon]).addTo(this.map);

    // Add bounding box if provided
    if (bounds) {
      const rectangle = [
        [bounds.south, bounds.west],
        [bounds.north, bounds.east]
      ];

      this.boundingBox = L.rectangle(rectangle, {
        color: 'rgba(59, 130, 246, 0.6)',
        weight: 2,
        fillColor: 'rgba(59, 130, 246, 0.2)',
        fillOpacity: 0.3
      }).addTo(this.map);

      // Fit map to bounds with padding
      this.map.fitBounds(rectangle, {
        padding: [50, 50]
      });
    } else if (zoom !== null) {
      // Pan to location with specified zoom
      this.map.setView([lat, lon], zoom);
    } else {
      // Just pan to location, keep current zoom
      this.map.panTo([lat, lon]);
    }
  }

  /**
   * Register callback for map clicks
   * @param {Function} callback - Callback function (lat, lon) => void
   */
  onMapClick(callback) {
    this.clickCallback = callback;
  }

  /**
   * Clear marker and bounding box
   */
  clear() {
    if (this.marker) {
      this.map.removeLayer(this.marker);
      this.marker = null;
    }

    if (this.boundingBox) {
      this.map.removeLayer(this.boundingBox);
      this.boundingBox = null;
    }
  }

  /**
   * Get current map center
   * @returns {Object} {lat, lon}
   */
  getCenter() {
    const center = this.map.getCenter();
    return {
      lat: center.lat,
      lon: center.lng
    };
  }

  /**
   * Get current zoom level
   * @returns {number}
   */
  getZoom() {
    return this.map.getZoom();
  }

  /**
   * Set map view
   * @param {Array} center - [lat, lon]
   * @param {number} zoom - Zoom level
   */
  setView(center, zoom) {
    this.map.setView(center, zoom);
  }

  /**
   * Calculate appropriate zoom level based on precision
   * @param {number} precisionLevel - Number of words (1-6)
   * @returns {number} Zoom level
   */
  static getZoomForPrecision(precisionLevel) {
    const zoomLevels = {
      1: 5,   // Regional (~630km)
      2: 8,   // Metro (~156km)
      3: 12,  // Neighborhood (~610m)
      4: 15,  // Street (~19m)
      5: 17,  // Door (~5m)
      6: 19   // Precise (~1.5m)
    };
    return zoomLevels[precisionLevel] || 12;
  }
}
