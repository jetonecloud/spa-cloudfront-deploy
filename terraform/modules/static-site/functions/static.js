// CloudFront Function (cloudfront-js-2.0), viewer request, mode "static".
//
// Static site generators write /about/index.html. S3 has no directory
// index, so map the pretty URL to the object:
//
//   /           -> /index.html
//   /about/     -> /about/index.html
//   /about      -> /about/index.html
//   /style.css  -> /style.css (unchanged)
//
// A path that does not exist stays a 404.
function handler(event) {
  var request = event.request;
  var uri = request.uri;

  if (uri.endsWith('/')) {
    request.uri = uri + 'index.html';
    return request;
  }

  var last = uri.substring(uri.lastIndexOf('/') + 1);
  if (last.indexOf('.') === -1) {
    request.uri = uri + '/index.html';
  }

  return request;
}
