# ---- A Dockerfile is a recipe for building a container image ----

# Start from an official, small Node.js image
FROM node:22-alpine

# Run in production mode
ENV NODE_ENV=production

# All following commands run inside /app in the image
WORKDIR /app

# Copy only the dependency list first, so Docker can cache this layer
COPY package*.json ./
RUN npm ci --omit=dev

# Copy the application code
COPY src ./src

# Don't run as root inside the container (security best practice)
USER node

# Document which port the app listens on
EXPOSE 3000

# Docker checks this to know whether the container is healthy
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://localhost:3000/health || exit 1

# The command that runs when the container starts
CMD ["node", "src/server.js"]
