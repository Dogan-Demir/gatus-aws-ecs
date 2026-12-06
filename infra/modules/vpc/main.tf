resource "aws_vpc" "gatus_vpc" {
  cidr_block = var.vpc_cidr
}

resource "aws_internet_gateway" "gatus_gw" {
  vpc_id = aws_vpc.gatus_vpc.id

}

# We only ever use this locally so no point making it a variable since its a mapping rather than 
# values that change we pass in the variable which is a list of the azs

locals {
  az_index = { for i, az in var.azs : az => i }
}

resource "aws_subnet" "public_subnet" {

  for_each = local.az_index

  vpc_id     = aws_vpc.gatus_vpc.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, each.value)

  availability_zone = each.key

  map_public_ip_on_launch = true
}

resource "aws_subnet" "private_subnet" {

  for_each = local.az_index

  vpc_id     = aws_vpc.gatus_vpc.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, each.value + 10)

  availability_zone = each.key

}



resource "aws_route_table" "public_routetable" {
  vpc_id = aws_vpc.gatus_vpc.id
}



resource "aws_route" "public_route" {
  route_table_id         = aws_route_table.public_routetable.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.gatus_gw.id

}

resource "aws_route_table_association" "public_association" {

  for_each       = aws_subnet.public_subnet
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public_routetable.id


}

resource "aws_eip" "nat_eip" {
  # since we need two eips (one for each nat) we can use a for each 
  # looping over the public subnets is just a convienenet way to get one eip per subnet as each subnet has a 
  # nat gateway
  for_each = aws_subnet.public_subnet
  domain   = "vpc"

  tags = { Name = "gatus-nat-eip-${each.key}" }

}

resource "aws_nat_gateway" "nat_gateway" {
  # the reason we loop over the public subnets is because the nats live in the public subnets 
  # we have one nat per az not per subnet but since our subnet to az mapping is 1:1 its the same as saying per subnet

  for_each      = aws_subnet.public_subnet
  allocation_id = aws_eip.nat_eip[each.key].id
  subnet_id     = each.value.id

  depends_on = [aws_internet_gateway.gatus_gw]
}

resource "aws_route_table" "private_routetables" {
  for_each = aws_subnet.private_subnet
  vpc_id   = aws_vpc.gatus_vpc.id

  tags = { Name = "gatus-private-route-table-${each.key}" }
}

resource "aws_route" "private_routes" {
  for_each               = aws_route_table.private_routetables
  route_table_id         = each.value.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat_gateway[each.key].id
}
resource "aws_route_table_association" "private_associations" {
  for_each       = aws_subnet.private_subnet
  route_table_id = aws_route_table.private_routetables[each.key].id
  subnet_id      = each.value.id
}