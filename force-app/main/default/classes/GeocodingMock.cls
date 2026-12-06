@isTest
public class GeocodingMock implements HttpCalloutMock {

    private Integer statusCode;
    private String body;

    public GeocodingMock(Integer statusCode, String body) {
        this.statusCode = statusCode;
        this.body = body;
    }

    // Convenience builders for the most common replies
    public static GeocodingMock found(String lat, String lon) {
        return new GeocodingMock(200,
            '[{"lat":"' + lat + '","lon":"' + lon + '"}]');
    }

    public static GeocodingMock notFound() {
        return new GeocodingMock(200, '[]');
    }

    public HttpResponse respond(HttpRequest req) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(statusCode);
        res.setHeader('Content-Type', 'application/json');
        res.setBody(body);
        return res;
    }
}