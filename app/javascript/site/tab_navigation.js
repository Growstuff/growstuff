$(document).ready(function() {
    var url = location.href.replace(/\/$/, '');

    // The hash may be for another part of the page, not a tab.
    var triggerEl = location.hash && document.querySelector('#myTab a[href="#' + url.split('#')[1] + '"]');
    if (triggerEl) {
        var tab = new bootstrap.Tab(triggerEl);
        tab.show();
        url = location.href.replace(/\/#/, '#');
        history.replaceState(null, null, url);
        setTimeout(function() {
            $(window).scrollTop(0);
        }, 20);
    }

    $('a[data-bs-toggle="tab"]').on('click', function() {
        var newUrl;
        var hash = $(this).attr('href');
        newUrl = url.split('#')[0] + hash;
        history.replaceState(null, null, newUrl);
    });
});
