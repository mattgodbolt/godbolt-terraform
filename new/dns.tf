resource "aws_route53_zone" "xania" {
  name    = "xania.org"
  comment = "xania.org domain"
}

resource "aws_route53domains_registered_domain" "xania" {
  domain_name = "xania.org"

  dynamic "name_server" {
    for_each = toset(aws_route53_zone.xania.name_servers)
    content {
      name = name_server.value
    }
  }
}

resource "aws_route53_record" "acm" {
  for_each = {
    for dvo in aws_acm_certificate.xania-org.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  zone_id         = aws_route53_zone.xania.zone_id
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
}

# # well, poo, RIP dyndns
# # resource "aws_route53_record" "home" {
# #       name    = "home"
# #   zone_id = aws_route53_zone.xania.zone_id
# #   type    = "A"
# #   ttl = 60
# #   records = ["168.91.230.10"]
# # }

resource "aws_route53_record" "phoenix" {
  name    = "phoenix"
  zone_id = aws_route53_zone.xania.zone_id
  type    = "A"
  ttl     = 3600
  records = ["192.168.7.240"]
}

# Grade tracker dashboard on phoenix (nginx picks the site by Host header).
resource "aws_route53_record" "grades" {
  name    = "grades"
  zone_id = aws_route53_zone.xania.zone_id
  type    = "CNAME"
  ttl     = 3600
  records = ["phoenix.xania.org"]
}

resource "aws_route53_record" "naboo" {
  name    = "naboo"
  zone_id = aws_route53_zone.xania.zone_id
  type    = "A"
  ttl     = 360
  records = ["192.168.7.236"]
}

# NUC under the lounge TV (DHCP reservation on the eero). Phone remote on :8090.
resource "aws_route53_record" "tvbox" {
  name    = "tvbox"
  zone_id = aws_route53_zone.xania.zone_id
  type    = "A"
  ttl     = 3600
  records = ["192.168.7.224"]
}

resource "aws_route53_record" "beebide" {
  for_each = {
    a    = "A"
    aaaa = "AAAA"
  }
  zone_id = aws_route53_zone.xania.zone_id
  name    = "beebide.xania.org"
  type    = each.value
  alias {
    name                   = aws_cloudfront_distribution.beebide-xania-org.domain_name
    zone_id                = aws_cloudfront_distribution.beebide-xania-org.hosted_zone_id
    evaluate_target_health = false
  }
}

// https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site
resource "aws_route53_record" "slides" {
  for_each = {
    old-dog-new-tricks = "old-dog-new-tricks"
  }
  zone_id = aws_route53_zone.xania.zone_id
  name    = "${each.value}.xania.org"
  type    = "CNAME"
  ttl     = 3600
  records = ["mattgodbolt.github.io"]
}


resource "aws_route53_record" "spf" {
  zone_id = aws_route53_zone.xania.zone_id
  name    = ""
  type    = "TXT"
  ttl     = 3600
  records = [
    "v=spf1 include:_spf.google.com ~all",
    "v=DMARC1;p=none;sp=quarantine;rua=mailto:matt+dmarc@xania.org",
    "google-site-verification=uCqzvXJNW3IV25ZPjOmXyrTBA_dwzpo57znHNWU11s0",
    "google-site-verification=tU6ILlM2LbgGe0MLMVVGSe5IOVo8kPBbms10x1uXnZs"
  ]
}

# The public key Google signs our mail with. A TXT string holds at most 255 characters, so the
# value is split in two, and readers join it back together.
resource "aws_route53_record" "xania-dkim" {
  zone_id = aws_route53_zone.xania.zone_id
  name    = "google._domainkey"
  type    = "TXT"
  ttl     = 3600
  records = [join("\"\"", [
    "v=DKIM1; k=rsa; p=MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAkxB/BGpshhHUTtzfZIR65k3vAbkt2d9FyZwh62zTSFSvUCgZgLtyvx08ARMetygvWhxK5wHjKUauwotjH5gb8vWLPZq/hxL8HP4A2/m4OiAR+akGqwLNaSNqZzKTkHwztPPgupFafqhDWfXQmchFLr249lVOfYvs1n5Ob7Po7Tej2O9b6U/ZFKQHCasODdMLD",
    "+zDanFfsMOxU1ExKJvd10P4GY/I22Hf+omY5+r0SdL39BektHReXYdTZArHOHaHiK0eYN646YRtmlGrizxl3zh9KqeZ1z2T6Wgrfnq/IqMq17z+XhQVMmceVfawFvIlgIya/ZMXIIFWEdWQOdtkbwIDAQAB",
  ])]
}

resource "aws_route53_record" "mail" {
  name    = ""
  type    = "MX"
  ttl     = 3600
  zone_id = aws_route53_zone.xania.zone_id
  records = [
    "1 aspmx.l.google.com",
    "5 alt1.aspmx.l.google.com",
    "5 alt2.aspmx.l.google.com",
    "10 alt3.aspmx.l.google.com",
    "10 alt4.aspmx.l.google.com",
  ]
}
