/** @type {import('next').NextConfig} */
const nextConfig = {
  // Standalone mode ko enable karta hai (Assignment Requirement)
  output: 'standalone',
  
  // Kyunki hum images external service se optimize karwayenge
  images: {
    unoptimized: false,
    domains: [], // Agar external domains se images aa rahi hain toh yahan daalna
  },
}

module.exports = nextConfig