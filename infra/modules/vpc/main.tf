resource "aws_vpc" "gatus_vpc" {
  cidr_block = var.vpc_cidr


}

resource "aws_internet_gateway" "gatus_gw" {
  vpc_id = aws_vpc.gatus_vpc.id

}

resource "aws_subnet" "subnetA" {
  vpc_id     = aws_vpc.gatus_vpc.id
  cidr_block = var.subnet_a_cidr

  availability_zone       = var.subnet_a_availability_zone
  map_public_ip_on_launch = true
  #   true by default 

}
resource "aws_subnet" "subnetB" {
  vpc_id     = aws_vpc.gatus_vpc.id
  cidr_block = var.subnet_b_cidr

  availability_zone = var.subnet_b_availability_zone

  map_public_ip_on_launch = true
  #   true by default
}


resource "aws_route_table" "gatus_routetable" {
  vpc_id = aws_vpc.gatus_vpc.id
}



resource "aws_route" "r" {
  route_table_id         = aws_route_table.gatus_routetable.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.gatus_gw.id

}

resource "aws_route_table_association" "subA" {
  subnet_id      = aws_subnet.subnetA.id
  route_table_id = aws_route_table.gatus_routetable.id
}
resource "aws_route_table_association" "subB" {
  subnet_id      = aws_subnet.subnetB.id
  route_table_id = aws_route_table.gatus_routetable.id
}