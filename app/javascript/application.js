// The site's jQuery-era scripts expect these as globals, and jQuery plugins
// attach to window.jQuery, so globals must be set before anything else loads.
import './globals';

import 'jquery-ujs';
import 'jquery-ui/dist/jquery-ui';
import 'leaflet.markercluster';

import './site/auto_suggest';
import './site/crop_filters';
import './site/crop_job_season';
import './site/domesticated_animals';
import './site/copy_credit';
import './site/cropmap';
import './site/ecocrop_link';
import './site/ecocrop_find';
import './site/editable';
import './site/finish_toggle';
import './site/job_ideas';
import './site/job_notepad';
import './site/likes';
import './site/label_preferences';
import './site/members';
import './site/navbar_search';
import { initNotificationBell } from './site/notification_bell';
import './site/packet_sheet';
import './site/places';
import './site/planting_alternate_name';
import './site/seed_source_fields';
import './site/shareon';
import './site/tab_navigation';
import './site/year_splash';
import './site/year_story';
import { initFlashMessages } from './site/flash_messages';

document.addEventListener('DOMContentLoaded', function() {
  initFlashMessages();
  initNotificationBell();
  var popoverTrigger = Array.prototype.slice.call(document.querySelectorAll('[data-bs-toggle="popover"]'));
  popoverTrigger.map(function(popoverTrigger2) {
    return new bootstrap.Popover(popoverTrigger2);
  });

  var tooltipTrigger = Array.prototype.slice.call(document.querySelectorAll('[data-bs-toggle="tooltip"]'));
  tooltipTrigger.map(function(tooltipTrigger2) {
    return new bootstrap.Tooltip(tooltipTrigger2);
  });
});

// The bands of a planting's frost timeline sit side by side, so only one says its piece at a time.
document.addEventListener('show.bs.tooltip', function(event) {
  document.querySelectorAll('.frost-band').forEach(function(band) {
    if (band !== event.target) {
      var tooltip = bootstrap.Tooltip.getInstance(band);
      if (tooltip) tooltip.hide();
    }
  });
});

// Tell the server which time zone the browser is in, so "today" and "yesterday"
// are the member's own days.
try {
  document.cookie = 'timezone=' + encodeURIComponent(Intl.DateTimeFormat().resolvedOptions().timeZone) +
    '; path=/; max-age=31536000; SameSite=Lax';
} catch (error) {
  // No time zone to send: the server's is used.
}
