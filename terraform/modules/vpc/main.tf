data "aws_availability_zones" "available" {
  state = "available"
}

# Derive every subnet CIDR from the account's /16, so each root passes only
# vpc_cidr. cidrsubnet(cidr, 8, N) carves a /24 at offset N in the /16.
#   public -> .1,.2  (i+1)   app -> .11,.12 (i+11)   data -> .21,.22 (i+21)
locals {
  azs = slice(data.aws_availability_zones.available.names, 0, var.az_count)

  public_subnets = {
    for i, az in local.azs : az => { cidr = cidrsubnet(var.vpc_cidr, 8, i + 1), az = az }
  }
  private_app_subnets = {
    for i, az in local.azs : az => { cidr = cidrsubnet(var.vpc_cidr, 8, i + 11), az = az }
  }
  private_data_subnets = {
    for i, az in local.azs : az => { cidr = cidrsubnet(var.vpc_cidr, 8, i + 21), az = az }
  }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = merge(var.tags, { Name = "${var.project}-${var.environment}-vpc" })
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.project}-${var.environment}-igw" })
}

resource "aws_subnet" "public" {
  for_each                = local.public_subnets
  vpc_id                  = aws_vpc.this.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = true
  tags = merge(var.tags, {
    Name = "${var.project}-${var.environment}-public-${each.key}"
    Tier = "public"
  })
}

resource "aws_subnet" "private_app" {
  for_each          = local.private_app_subnets
  vpc_id            = aws_vpc.this.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags = merge(var.tags, {
    Name = "${var.project}-${var.environment}-private-app-${each.key}"
    Tier = "private-app"
  })
}

resource "aws_subnet" "private_data" {
  for_each          = local.private_data_subnets
  vpc_id            = aws_vpc.this.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az
  tags = merge(var.tags, {
    Name = "${var.project}-${var.environment}-private-data-${each.key}"
    Tier = "private-data"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.project}-${var.environment}-public-rt" })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# private-app + private-data: route tables with NO default route (no NAT by
# default). Add NAT or VPC endpoints before workloads in private-app need to
# reach the internet (e.g. to pull container images). The data tier stays
# isolated by design.
resource "aws_route_table" "private_app" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.project}-${var.environment}-private-app-rt" })
}

resource "aws_route_table_association" "private_app" {
  for_each       = aws_subnet.private_app
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_app.id
}

resource "aws_route_table" "private_data" {
  vpc_id = aws_vpc.this.id
  tags   = merge(var.tags, { Name = "${var.project}-${var.environment}-private-data-rt" })
}

resource "aws_route_table_association" "private_data" {
  for_each       = aws_subnet.private_data
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private_data.id
}
