# ooopsie.dev: the OoOpsie viewer, served by GitHub Pages from mattgodbolt/ooopsie.

# Route 53 made this zone when it registered the domain, so it is looked up, not created.
data "aws_route53_zone" "ooopsie" {
  name = "ooopsie.dev"
}

# Proves to GitHub that the domain is ours, so that nobody else can host a Pages site on it.
resource "aws_route53_record" "ooopsie-github-challenge" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "_github-pages-challenge-mattgodbolt.ooopsie.dev"
  type    = "TXT"
  ttl     = 300
  records = ["ff8a8adbe39770332f50d414c3688d"]
}

# GitHub Pages' addresses, from
# https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site
resource "aws_route53_record" "ooopsie" {
  for_each = {
    A    = ["185.199.108.153", "185.199.109.153", "185.199.110.153", "185.199.111.153"]
    AAAA = ["2606:50c0:8000::153", "2606:50c0:8001::153", "2606:50c0:8002::153", "2606:50c0:8003::153"]
  }
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "ooopsie.dev"
  type    = each.key
  ttl     = 300
  records = each.value
}

resource "aws_route53_record" "ooopsie-www" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "www.ooopsie.dev"
  type    = "CNAME"
  ttl     = 300
  records = ["mattgodbolt.github.io"]
}

# Mail to ooopsie.dev goes to Google Workspace, as it does for godbolt.org.
resource "aws_route53_record" "ooopsie-mail" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "ooopsie.dev"
  type    = "MX"
  ttl     = 3600
  records = [
    "1 aspmx.l.google.com",
    "5 alt1.aspmx.l.google.com",
    "5 alt2.aspmx.l.google.com",
    "10 alt3.aspmx.l.google.com",
    "10 alt4.aspmx.l.google.com",
  ]
}

# Route 53 keeps every TXT value for a name in one record set, so any later ones belong here too.
resource "aws_route53_record" "ooopsie-txt" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "ooopsie.dev"
  type    = "TXT"
  ttl     = 3600
  records = [
    "v=spf1 include:_spf.google.com ~all",
    "google-site-verification=_ogkW6rWGU_VQ5w4PANpFdEVN-fvgtun3ZIajcqkBeM",
  ]
}

# Asks receivers to treat mail from ooopsie.dev as spam unless SPF or DKIM passes for ooopsie.dev
# itself. Our SPF passes for another domain, so this relies on Google's DKIM signature.
resource "aws_route53_record" "ooopsie-dmarc" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "_dmarc.ooopsie.dev"
  type    = "TXT"
  ttl     = 3600
  records = ["v=DMARC1; p=quarantine"]
}

# The public key Google signs our mail with. A TXT string holds at most 255 characters, so the
# value is split in two, and readers join it back together.
resource "aws_route53_record" "ooopsie-dkim" {
  zone_id = data.aws_route53_zone.ooopsie.zone_id
  name    = "google._domainkey.ooopsie.dev"
  type    = "TXT"
  ttl     = 3600
  records = [join("\"\"", [
    "v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAnH4OBJxgq4iMUEsF1w1yKWsG6xIQUjQSEfeL76wLGd6IBeqHcBmgaZif0fY1onhlyAhs22Xw84smh218i+CbxBk7f2kXncURlE4L0RacYa+Qx+zif/GGBPz8kAWCEn3aYFztQ7ZPpe4baRS1H9iby7KvRSTHUZ2w42TDOL1RjjWZmOt/ljGXiODGWU+TU/kjU",
    "W9x+QR3quGwWI1X526mcZH/ximqNnZyje2H7FZ4PdsNxKcXoEpnSROVE+g/JriEDmhsHjw0HgHmEhp+IHLeiQATwsvDF4HwBXiJNAKWEwoR0xDddVtBSKdzhqG7s+nMcJ/5XnlsxXJajtgIIum/+wIDAQAB",
  ])]
}

# The old address, ooopsie.xania.org, redirects here for good. The path and query string are kept,
# and browsers carry the #program=... part across by themselves.
resource "aws_cloudfront_function" "ooopsie-redirect" {
  name    = "ooopsie-redirect"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = <<-JS
    function handler(event) {
      const query = event.request.rawQueryString();
      return {
        statusCode: 301,
        statusDescription: "Moved Permanently",
        headers: {
          location: { value: "https://ooopsie.dev" + event.request.uri + (query ? "?" + query : "") },
        },
      };
    }
  JS
}

resource "aws_cloudfront_distribution" "ooopsie-redirect" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = "ooopsie.xania.org to ooopsie.dev"
  aliases         = ["ooopsie.xania.org"]
  price_class     = "PriceClass_100"

  # Never contacted, because the function answers everything, but CloudFront insists on one.
  origin {
    origin_id   = "unused"
    domain_name = "ooopsie.dev"
    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "unused"
    viewer_protocol_policy = "allow-all"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad" # AWS's managed CachingDisabled

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.ooopsie-redirect.arn
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate.xania-org.arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}

resource "aws_route53_record" "ooopsie-redirect" {
  for_each = {
    a    = "A"
    aaaa = "AAAA"
  }
  zone_id = aws_route53_zone.xania.zone_id
  name    = "ooopsie.xania.org"
  type    = each.value
  alias {
    name                   = aws_cloudfront_distribution.ooopsie-redirect.domain_name
    zone_id                = aws_cloudfront_distribution.ooopsie-redirect.hosted_zone_id
    evaluate_target_health = false
  }
}
